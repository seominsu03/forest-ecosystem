"""Convert selected GLB assets to indexed, baked Processing animation data.
No Processing launch, build or runtime tests. NumPy is local to this workspace.
"""
from pathlib import Path
import sys,json,struct,math,copy,shutil
sys.path.insert(0,str(Path(__file__).parent/'.asset-tools'))
import numpy as np
sys.stdout.reconfigure(encoding='utf-8')
ROOT=Path(__file__).resolve().parent.parent
SOURCES=ROOT/'에셋원본/3D_동물_후보'
DEST=ROOT/'ForestEcosystem/data/models3d'

def load(path):
    raw=path.read_bytes();length=struct.unpack_from('<I',raw,12)[0]
    d=json.loads(raw[20:20+length]);length2=struct.unpack_from('<I',raw,20+length)[0]
    return d,raw[28+length:28+length+length2]

def read(d,b,index):
    a=d['accessors'][index];v=d['bufferViews'][a['bufferView']]
    dt={5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]
    n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
    size=np.dtype(dt).itemsize
    result=np.ndarray((a['count'],n),dtype=dt,buffer=b,
      offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',n*size),size)).copy()
    if a.get('normalized'):
        maximum=np.iinfo(np.dtype(dt)).max;result=np.maximum(-1,result.astype(float)/maximum)
    return result

def quat_matrix(q):
    x,y,z,w=q;length=np.linalg.norm(q)
    if length:x,y,z,w=np.array(q)/length
    return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],
      [2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],
      [2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])

def sample(times,values,t,rotation,mode):
    i=max(0,min(len(times)-2,int(np.searchsorted(times,t,side='right')-1)))
    if len(times)==1:return values[0]
    u=np.clip((t-times[i])/max(1e-8,times[i+1]-times[i]),0,1)
    a,b=values[i],values[i+1]
    if mode=='STEP':return a
    if rotation:
        dot=float(np.dot(a,b))
        if dot<0:b=-b;dot=-dot
        if dot<.9995:
            angle=math.acos(min(1,dot));return (math.sin((1-u)*angle)*a+math.sin(u*angle)*b)/math.sin(angle)
        q=a*(1-u)+b*u;return q/max(1e-8,np.linalg.norm(q))
    return a*(1-u)+b*u

class Model:
    def __init__(self,path,ferret=False):
        self.d,self.blob=load(path);self.ferret=ferret;d=self.d
        if d.get('extensionsRequired'):raise ValueError('Compressed extension not supported')
        self.parent={c:i for i,n in enumerate(d['nodes']) for c in n.get('children',[])}
        self.clips={}
        for a in d.get('animations',[]):
            channels=[];duration=0
            for c in a['channels']:
                sampler=a['samplers'][c['sampler']];times=read(d,self.blob,sampler['input'])[:,0]
                values=read(d,self.blob,sampler['output']);duration=max(duration,float(times[-1]))
                mode=sampler.get('interpolation','LINEAR')
                if mode not in ('LINEAR','STEP'):raise ValueError(mode)
                channels.append((c['target']['node'],c['target']['path'],times,values,mode))
            self.clips[a['name'].lower()]=(duration,channels)
        self.parts=[]
        for ni,node in enumerate(d['nodes']):
            if 'mesh' not in node:continue
            for p in d['meshes'][node['mesh']]['primitives']:
                if p.get('mode',4)!=4:continue
                attrs=p['attributes'];pos=read(d,self.blob,attrs['POSITION']).astype(float)
                normal=read(d,self.blob,attrs['NORMAL']).astype(float)
                uv=read(d,self.blob,attrs['TEXCOORD_0']) if 'TEXCOORD_0' in attrs else np.zeros((len(pos),2))
                indices=read(d,self.blob,p['indices'])[:,0].astype(int) if 'indices' in p else np.arange(len(pos))
                keep=np.arange(len(pos));tris=indices.reshape(-1,3)
                # Cluster only the dense cat/ferret meshes. Keep material primitives separate.
                if len(tris)>1200 and (ferret or 'JOINTS_0' in attrs):
                    extent=np.ptp(pos,axis=0);cell=float(max(extent)) / (70 if not ferret else 60)
                    keys=np.round(pos/max(cell,1e-6)).astype(int)
                    _,first,inverse=np.unique(keys,axis=0,return_index=True,return_inverse=True)
                    remap=inverse[tris];valid=(remap[:,0]!=remap[:,1])&(remap[:,1]!=remap[:,2])&(remap[:,2]!=remap[:,0])
                    remap=remap[valid]
                    if len(remap):
                        _,unique=np.unique(np.sort(remap,axis=1),axis=0,return_index=True)
                        tris=remap[np.sort(unique)];keep=first
                part=dict(node=ni,position=pos[keep],normal=normal[keep],uv=uv[keep],indices=tris,
                    material=p.get('material',0),name=node.get('name','mesh'))
                if 'COLOR_0' in attrs:part['color']=read(d,self.blob,attrs['COLOR_0'])[keep,:3]
                if 'JOINTS_0' in attrs:
                    part['joints']=read(d,self.blob,attrs['JOINTS_0'])[keep].astype(int)
                    weights=read(d,self.blob,attrs['WEIGHTS_0'])[keep].astype(float)
                    part['weights']=weights/np.maximum(weights.sum(axis=1,keepdims=True),1e-8)
                    skin=d['skins'][node['skin']];part['skin_joints']=skin['joints']
                    inv=read(d,self.blob,skin['inverseBindMatrices'])
                    part['inverse_bind']=np.array([x.reshape(4,4,order='F') for x in inv])
                self.parts.append(part)
        base=self.pose(None,0);points=np.concatenate([p for p,n in base]);self.low=points.min(axis=0);self.high=points.max(axis=0)
        self.forward=1
        # All selected source muzzles face +Z; output is +X forward, -Y up.
        self.center=(self.low+self.high)/2
        target=1.50 if ferret else 1.85 if 'bengal' in path.name else 3.65
        self.scale=target/max(1e-6,self.high[1]-self.low[1])

    def matrices(self,clip,t):
        nodes=copy.deepcopy(self.d['nodes'])
        if clip in self.clips:
            duration,channels=self.clips[clip]
            for ni,path,times,values,mode in channels:
                nodes[ni][path]=sample(times,values,t,path=='rotation',mode)
        local=[]
        for n in nodes:
            if 'matrix' in n:m=np.array(n['matrix']).reshape(4,4,order='F')
            else:
                m=np.eye(4);m[:3,:3]=quat_matrix(n.get('rotation',[0,0,0,1]))@np.diag(n.get('scale',[1,1,1]));m[:3,3]=n.get('translation',[0,0,0])
            local.append(m)
        world={}
        def get(i):
            if i not in world:world[i]=get(self.parent[i])@local[i] if i in self.parent else local[i]
            return world[i]
        return [get(i) for i in range(len(nodes))]

    def pose(self,clip,t):
        matrices=self.matrices(clip,t);out=[]
        for p in self.parts:
            pts=p['position'];normal=p['normal'];hom=np.c_[pts,np.ones(len(pts))]
            if 'joints' in p:
                mats=np.array([matrices[j]@ib for j,ib in zip(p['skin_joints'],p['inverse_bind'])])
                transforms=(mats[p['joints']]*p['weights'][:,:,None,None]).sum(axis=1)
                pos=np.einsum('nij,nj->ni',transforms,hom)[:,:3]
                n=np.einsum('nij,nj->ni',transforms[:,:3,:3],normal)
            else:
                mat=matrices[p['node']];pos=(hom@mat.T)[:,:3];n=normal@np.linalg.inv(mat[:3,:3])
            n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-8)
            out.append((pos,n))
        return out

    def ferret_pose(self,pos,n,t,clip):
        if clip=='idle':return pos,n
        phase=t*math.tau/(.9 if clip=='walk' else .60)
        result=pos.copy();forward=pos[:,2]*self.forward;span=self.high-self.low
        height=(pos[:,1]-self.low[1])/span[1]
        # Soft vertex weights fold legs about their own shoulder/hip roots.
        center_f=(self.center[2]*self.forward)
        low=np.clip((.55-height)/.30,0,1)
        side=np.where(pos[:,0]>self.center[0],1,-1)
        front=forward>center_f
        offset=np.where(front,math.pi/2,0)+np.where(side>0,0,math.pi)
        theta=phase+offset;amount=np.sin(theta)*low
        result[:,2]+=self.forward*amount*span[2]*.037
        result[:,1]+=np.maximum(0,np.cos(theta))*low*span[1]*.075
        # Gentle spine flex and delayed tail sweep, with a continuous attachment weight.
        tail=np.clip((center_f-forward)/max(.1,span[2]*.4),0,1)
        result[:,0]+=np.sin(phase-tail*1.3)*tail**2*span[0]*.15
        result[:,1]+=math.sin(phase*2)*span[1]*.008
        return result,n

    def convert(self,key):
        folder=DEST/key;folder.mkdir(parents=True,exist_ok=True)
        textures=[]
        used_images=set()
        for material in self.d.get('materials',[]):
            base=material.get('pbrMetallicRoughness',{}).get('baseColorTexture')
            if base is not None:used_images.add(self.d['textures'][base['index']]['source'])
        for i,img in enumerate(self.d.get('images',[])):
            if i not in used_images or 'bufferView' not in img:continue
            view=self.d['bufferViews'][img['bufferView']];offset=view.get('byteOffset',0)
            ext='png' if img.get('mimeType')=='image/png' else 'jpg'
            name=f'texture_{i}.{ext}';(folder/name).write_bytes(self.blob[offset:offset+view['byteLength']]);textures.append((i,name))
        texture_names=dict(textures);materials=[]
        for m in self.d.get('materials',[]):
            p=m.get('pbrMetallicRoughness',{});rgb=np.array(p.get('baseColorFactor',[1,1,1,1])[:3])
            rgb=np.where(rgb<=.0031308,12.92*rgb,1.055*np.maximum(rgb,0)**(1/2.4)-.055)
            mat={'color':np.clip(np.round(rgb*255),0,255).astype(int).tolist()}
            if 'baseColorTexture' in p:
                tex=self.d['textures'][p['baseColorTexture']['index']];mat['texture']=texture_names.get(tex.get('source',-1),'')
            materials.append(mat)
        if key=='roe_deer':
            # Match the approved warm natural coat; avoid black-looking dark fur on legs.
            palette=[[166,127,86],[214,201,176],[103,80,56],[167,142,108]]
            for i,rgb in enumerate(palette):materials[i]['color']=rgb
        meta={'version':1,'source':str(key),'materials':materials,'parts':[],'clips':{},'vertexCount':sum(len(p['position']) for p in self.parts)}
        for p in self.parts:
            item={'material':p['material'],'count':len(p['position']),'indices':p['indices'].reshape(-1).tolist(),'uv':p['uv'].reshape(-1).astype(float).tolist()}
            if 'color' in p:
                v=np.clip(p['color'],0,1);v=np.where(v<=.0031308,12.92*v,1.055*v**(1/2.4)-.055)
                item['color']=np.round(v*255).astype(int).reshape(-1).tolist()
            meta['parts'].append(item)
        clips=['idle','walk','run']
        if 'eat' in self.clips:clips.append('eat')
        elif 'graze' in self.clips:clips.append('graze')
        for clip in clips:
            duration=self.clips.get(clip,(.9 if clip=='walk' else .6 if clip=='run' else 3,[]))[0]
            frames=12 if clip=='idle' else 24
            if clip not in self.clips and not self.ferret:
                source='walk' if clip=='run' else 'idle'
            else:source=clip
            path=folder/(clip+'.bin')
            with path.open('wb') as f:
                for i in range(frames):
                    t=duration*i/frames
                    poses=self.pose(source,t)
                    chunks=[]
                    for p,(pos,n) in zip(self.parts,poses):
                        if self.ferret:pos,n=self.ferret_pose(pos,n,t,clip)
                        # Match existing Processing convention, preserving source UVs/materials.
                        q=np.c_[(pos[:,2]-self.center[2])*self.forward,-(pos[:,1]-self.low[1]),pos[:,0]-self.center[0]]*self.scale
                        norm=np.c_[n[:,2]*self.forward,-n[:,1],n[:,0]]
                        chunks.append(np.c_[q,norm].astype('>f4'))
                    # concatenate may normalize arrays to native byte order.
                    # Convert only AFTER concatenation so Java BIG_ENDIAN reads the same floats.
                    frame_data = np.concatenate(chunks)
                    if not np.isfinite(frame_data).all():
                        raise ValueError(f'{key}/{clip}: non-finite source frame')
                    f.write(frame_data.astype('>f4').tobytes())
            meta['clips'][clip]={'duration':duration,'frames':frames,'file':path.name}
        (folder/'model.json').write_text(json.dumps(meta,separators=(',',':')),encoding='utf-8')
        print(key,{'vertices':meta['vertexCount'],'triangles':sum(len(p['indices']) for p in self.parts),'clips':list(meta['clips']),'forward':self.forward})

def main():
    DEST.mkdir(exist_ok=True)
    for key,file in [('roe_deer','roe_deer_vinish.glb'),('water_deer','고라니_수정본/water_deer_modified.glb'),('leopard_cat','bengal_cat_vinish.glb'),('marten','ferret_poly_google.glb')]:
        Model(SOURCES/file,key=='marten').convert(key)
    (DEST/'SOURCES.md').write_text('''# 외부 동물 3D 모델\n\n- 노루: Roe Deer Buck — vinish.dev, https://vinish.dev/free-3d-models/deer-elk-and-moose, CC BY 4.0. 압축 tevy 모델 대신 비압축 원본 사용.\n- 고라니: White-Tailed Doe — vinish.dev, 같은 페이지, CC BY 4.0. 황갈색 털·꼬리·목·주둥이·송곳니 수정.\n- 삵 대체: Bengal Cat — vinish.dev, https://vinish.dev/free-3d-models/cats, CC BY 4.0. 경량화 및 원본 동작 베이크.\n- 담비 대체: Ferret — Poly by Google, https://poly.pizza/m/4I1SBFHWuSo, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). 정적 메시 경량화 후 걷기·달리기·꼬리 움직임을 절차적으로 생성.\n\nCC BY 4.0: https://creativecommons.org/licenses/by/4.0/\n수정 공통: 좌표·크기 정규화, 메시 경량화, GLB 동작을 CPU 계산한 위치·법선 프레임으로 변환. 원본 이미지 텍스처 유지. 노루·고라니·삵은 원본 동작 데이터, 담비는 원본에 없던 단순화된 메시 변형 동작이다. 별도 GLB 로더나 런타임 라이브러리가 필요하지 않다.\n\n원본 GLB는 로컬에 보존하고 실행에 필요한 변환 데이터·텍스처는 Git에 포함한다. 제작자·라이선스·수정 고지는 각 모델 폴더 NOTICE.md를 참조한다. 앱 실행·Processing 빌드·테스트 미수행.\n''',encoding='utf-8')

if __name__=='__main__':main()
