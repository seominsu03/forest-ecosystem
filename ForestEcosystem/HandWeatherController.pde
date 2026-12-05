import processing.video.*;
import ai.onnxruntime.*;
import java.nio.*;
import java.util.*;

// Tested standalone landmark geometry, adapted to a lazy webcam controller.
class HandWeatherController {
  final PApplet parent;
  final WeatherVisuals weather;
  Capture webcam;
  String[] cameras = new String[0];
  OrtEnvironment env;
  OrtSession palmNet, handNet;
  PImage preview;
  PVector[] joints;
  int cameraIndex, gesture, upVotes, downVotes, ignored;
  long measureStart = -1, frameAt, openedAt, lastInference;
  boolean windowOpen;
  ViewDataSource source;
  long measurementRun, measurementGeneration, lastOpenAt;
  int openSamples, fistSamples;
  boolean palmSeen, lightningCandidate, lightningAllowed;

  void connect(ViewDataSource source,SimulationSnapshot snapshot) {
    this.source=source;
    long generation=source instanceof SimulationNoticeDataSource?((SimulationNoticeDataSource)source).noticeGeneration():0;
    if(measuring() && (measurementRun!=snapshot.runId || measurementGeneration!=generation))cancelMeasurement();
  }
  String message="카메라를 열어 주세요", result="아직 측정하지 않았습니다", gestureReason="";
  final int[][] BONES={{0,1,2,3,4},{0,5,6,7,8},{5,9,10,11,12},{9,13,14,15,16},{13,17,18,19,20},{0,17}};

  HandWeatherController(PApplet parent, WeatherVisuals weather) {
    this.parent=parent; this.weather=weather;
    parent.registerMethod("dispose",this);
  }

  boolean prepareModels() throws OrtException {
    if(palmNet!=null && handNet!=null)return true;
    env=OrtEnvironment.getEnvironment();
    try(OrtSession.SessionOptions opts=new OrtSession.SessionOptions()) {
      opts.setIntraOpNumThreads(2);
      byte[] palm=loadBytes("vision/palm_detection_mediapipe_2023feb.onnx");
      byte[] hand=loadBytes("vision/handpose_estimation_mediapipe_2023feb.onnx");
      if(palm==null || hand==null)throw new IllegalStateException("data/vision 손 모델 파일이 없습니다");
      palmNet=env.createSession(palm,opts);
      try { handNet=env.createSession(hand,opts); }
      catch(OrtException e) { palmNet.close();palmNet=null;throw e; }
    }
    return true;
  }

  void openCamera() {
    stopCapture(); windowOpen=true; message="카메라 준비 중";
    try {
      prepareModels(); cameras=Capture.list();
      if(cameras==null)cameras=new String[0];
      if(cameras.length==0)throw new IllegalStateException("카메라가 없습니다");
      cameraIndex=constrain(cameraIndex,0,cameras.length-1);
      // Video 2.2.2 defaults to a GPU buffer in P3D. Select its existing CPU path
      // during construction, restoring the global preference immediately afterward.
      java.lang.reflect.Field flag=processing.video.Video.class.getDeclaredField("useGLBufferSink");
      flag.setAccessible(true);
      boolean previous=flag.getBoolean(null);
      try { flag.setBoolean(null,false); webcam=new Capture(parent,640,480,cameras[cameraIndex]); }
      finally { flag.setBoolean(null,previous); }
      openedAt=System.nanoTime(); frameAt=0; lastInference=0; webcam.start();
    } catch(Exception e) { fail("카메라·모델 오류: "+e.getMessage()); }
      catch(LinkageError e) { fail("Video/ONNX 라이브러리 오류: "+e.getMessage()); }
  }

  boolean ready() { return webcam!=null && preview!=null && System.nanoTime()-frameAt<500000000L && measureStart<0; }
  boolean measuring() { return measureStart>=0; }
  float progress() { return measuring()?constrain((float)((System.nanoTime()-measureStart)/5000000000.0),0,1):0; }

  void beginMeasurement() {
    if(!ready())return;
    upVotes=downVotes=ignored=0; measureStart=System.nanoTime();
    openSamples=fistSamples=0;palmSeen=lightningCandidate=false;
    SimulationSnapshot snapshot=source==null?null:source.snapshot();
    measurementRun=snapshot==null?-1:snapshot.runId;
    measurementGeneration=source instanceof SimulationNoticeDataSource?((SimulationNoticeDataSource)source).noticeGeneration():0;
    lightningAllowed=snapshot!=null && snapshot.state==SimulationState.RUNNING && snapshot.weather==WeatherType.RAIN;
    result="측정 중 · 결과가 나오기 전에는 날씨를 유지합니다";
  }
  void cancelMeasurement() { if(measuring()){measureStart=-1;result="측정 취소 · 기존 날씨 유지";} }
  void nextCamera() { if(measuring() || cameras.length<2)return; cameraIndex=(cameraIndex+1)%cameras.length;openCamera(); }

  void update() {
    if(!windowOpen || webcam==null)return;
    try {
      long now=System.nanoTime();
      if(measuring() && now-measureStart>=5000000000L)finishMeasurement();
      if(webcam.available()) {
        webcam.read(); preview=webcam.get(); frameAt=now;
        if(now-lastInference>=180000000L) {
          lastInference=now; joints=detect(preview); gesture=classify(joints);
          message=joints==null?"손을 찾지 못했습니다":gesture==1?"엄지 위 · 긍정":gesture==-1?"엄지 아래 · 부정":"다른 손모양 · 반영 안 함";
          // Count fresh frames only, and never accept an inference after the deadline.
          if(measuring() && System.nanoTime()-measureStart<5000000000L) {
            observeLightning(joints);
            if(gesture==1)upVotes++;else if(gesture==-1)downVotes++;else ignored++;
          }
        }
      }
      now=System.nanoTime();
      if(measuring() && now-measureStart>=5000000000L)finishMeasurement();
      if((frameAt==0 && now-openedAt>5000000000L) || (frameAt!=0 && now-frameAt>5000000000L))fail("카메라 영상이 오지 않습니다 · 다시 연결해 주세요");
      else if(frameAt!=0 && now-frameAt>500000000L) {joints=null;gesture=0;message="새 카메라 영상 대기 중";}
    } catch(Exception e) {fail("손 인식 오류: "+e.getMessage());}
      catch(LinkageError e) {fail("인식 라이브러리 오류: "+e.getMessage());}
  }

  void finishMeasurement() {
    measureStart=-1;
    int valid=upVotes+downVotes;
    if(lightningCandidate) {
      SimulationSnapshot snapshot=source==null?null:source.snapshot();
      if(snapshot!=null && snapshot.runId==measurementRun && snapshot.state==SimulationState.RUNNING && snapshot.weather==WeatherType.RAIN) {
        source.submit(new SimulationRequest(CommandType.STRIKE_LIGHTNING));
        result="낙뢰 요청 · 날씨 변경 없음";
      } else result="낙뢰 반영 안 함 · 진행 중인 비 날씨가 아닙니다";
      return;
    }
    if(valid<5)result="반영 안 함 · 유효한 손모양 부족";
    else if(upVotes/(float)valid>=0.6){weather.setRain(false);result="긍정 · 맑음 적용";}
    else if(downVotes/(float)valid>=0.6){weather.setRain(true);result="부정 · 비 적용";}
    else result="반영 안 함 · 방향이 섞임";
  }

  void fail(String text) { cancelMeasurement();message=text;result="오류 · 기존 날씨 유지";stopCapture();println(text); }
  void stopCapture() {
    measureStart=-1; joints=null; preview=null; gesture=0;
    Capture old=webcam;webcam=null;
    if(old!=null){try{old.stop();}catch(Exception e){println(e);}try{old.dispose();}catch(Exception e){println(e);}}
  }
  void closeCamera() {cancelMeasurement();stopCapture();windowOpen=false;}
  public synchronized void dispose() {
    closeCamera();
    try{if(palmNet!=null)palmNet.close();}catch(Exception e){println(e);}
    try{if(handNet!=null)handNet.close();}catch(Exception e){println(e);}
    palmNet=null;handNet=null;
  }
PVector[] detect(PImage frame) throws OrtException {
  frame.loadPixels();
  float scale=max(frame.width,frame.height)/192.0;
  float padX=(192-frame.width/scale)/2, padY=(192-frame.height/scale)/2;
  float[] input=new float[192*192*3];
  for(int y=0;y<192;y++)for(int x=0;x<192;x++) sample(frame,(x-padX)*scale,(y-padY)*scale,input,(y*192+x)*3);
  float[] boxes=null,scores=null;
  try(OnnxTensor t=OnnxTensor.createTensor(env,FloatBuffer.wrap(input),new long[]{1,192,192,3});OrtSession.Result out=palmNet.run(Collections.singletonMap(palmNet.getInputNames().iterator().next(),t))){
    for(Map.Entry<String,OnnxValue> entry:out){OnnxTensor value=(OnnxTensor)entry.getValue();FloatBuffer b=value.getFloatBuffer();float[] a=new float[b.remaining()];b.get(a);if(a.length==2016*18)boxes=a;else if(a.length==2016)scores=a;}
  }
  if(boxes==null||scores==null)throw new IllegalStateException("손바닥 모델 출력 형식 불일치");
  int best=-1;float highest=0.55;
  for(int i=0;i<scores.length;i++){float s=1/(1+exp(-scores[i]));if(s>highest){highest=s;best=i;}}
  if(best<0)return null;
  int grid=best<1152?24:12, repeat=best<1152?2:6, cell=(best<1152?best:best-1152)/repeat;
  float ax=(cell%grid+0.5)/grid*192,ay=(cell/grid+0.5)/grid*192;
  PVector[] palm=new PVector[7];
  for(int i=0;i<7;i++)palm[i]=new PVector((boxes[best*18+4+i*2]+ax-padX)*scale,(boxes[best*18+5+i*2]+ay-padY)*scale);
  // Basis aligns wrist -> middle knuckle upward in model space.
  PVector vertical=PVector.sub(palm[0],palm[2]);vertical.normalize();
  PVector horizontal=new PVector(vertical.y,-vertical.x);
  float loX=Float.MAX_VALUE,loY=Float.MAX_VALUE,hiX=-Float.MAX_VALUE,hiY=-Float.MAX_VALUE;
  for(PVector p:palm){float x=p.dot(horizontal),y=p.dot(vertical);loX=min(loX,x);hiX=max(hiX,x);loY=min(loY,y);hiY=max(hiY,y);}
  float cx=(loX+hiX)/2,cy=(loY+hiY)/2-(hiY-loY)*0.4;
  float side=max(hiX-loX,hiY-loY)*3;
  if(side<10)return null;
  float[] handInput=new float[224*224*3];
  for(int y=0;y<224;y++)for(int x=0;x<224;x++){
    float u=cx+(x/224.0-0.5)*side,v=cy+(y/224.0-0.5)*side;
    sample(frame,horizontal.x*u+vertical.x*v,horizontal.y*u+vertical.y*v,handInput,(y*224+x)*3);
  }
  float[] landmark=null;float confidence=0;
  try(OnnxTensor t=OnnxTensor.createTensor(env,FloatBuffer.wrap(handInput),new long[]{1,224,224,3});OrtSession.Result out=handNet.run(Collections.singletonMap(handNet.getInputNames().iterator().next(),t))){
    // OpenCV Zoo hand model: Identity=screen joints, Identity_1=presence.
    OnnxTensor lm=(OnnxTensor)out.get("Identity").get(); FloatBuffer b=lm.getFloatBuffer();landmark=new float[b.remaining()];b.get(landmark);
    confidence=((OnnxTensor)out.get("Identity_1").get()).getFloatBuffer().get();
  }
  if(confidence<0.75)return null;
  PVector[] points=new PVector[21];
  for(int i=0;i<21;i++){float u=cx+(landmark[i*3]/224-0.5)*side,v=cy+(landmark[i*3+1]/224-0.5)*side;points[i]=new PVector(horizontal.x*u+vertical.x*v,horizontal.y*u+vertical.y*v);}
  return points;
}

void sample(PImage f,float x,float y,float[] a,int offset){
  int ix=round(x),iy=round(y);if(ix<0||iy<0||ix>=f.width||iy>=f.height)return;
  int c=f.pixels[iy*f.width+ix]; a[offset]=((c>>16)&255)/255.0; a[offset+1]=((c>>8)&255)/255.0;a[offset+2]=(c&255)/255.0;
}
float angleAt(PVector a,PVector b,PVector c){PVector u=PVector.sub(a,b),v=PVector.sub(c,b);return degrees(PVector.angleBetween(u,v));}
int classify(PVector[] p){
  gestureReason="";
  if(p==null){gestureReason="손 관절 미검출";return 0;}
  float palm=PVector.dist(p[0],p[9]);if(palm<12){gestureReason="손을 조금 더 가까이 보여 주세요";return 0;}
  // Require both straightness and reach before calling a finger extended.
  // A curled fingertip can overlap its PIP in a rotated thumbs-down pose.
  for(int base=5;base<=17;base+=4){
    float angle=angleAt(p[base],p[base+1],p[base+3]);
    float reach=PVector.dist(p[base+3],p[0])/max(1,PVector.dist(p[base+1],p[0]));
    if(angle>150 && reach>1.08){gestureReason="엄지 외 손가락을 접어 주세요\n검출 손가락: "+(1+(base-5)/4);return 0;}
  }
  if(angleAt(p[2],p[3],p[4])<135 || PVector.dist(p[2],p[4])<palm*0.45){gestureReason="엄지를 더 펴 주세요";return 0;}
  float dx=p[4].x-p[2].x,dy=p[4].y-p[2].y;
  if(abs(dy)<abs(dx) || abs(dy)<palm*0.35){gestureReason="엄지가 위 또는 아래를 향하게 해 주세요";return 0;}
  gestureReason=dy<0?"위 방향 확인":"아래 방향 확인";
  return dy<0?1:-1;
}


  void observeLightning(PVector[] p) {
    if(!lightningAllowed || lightningCandidate)return;
    int pose=lightningPose(p);
    long now=System.nanoTime();
    if(pose==1){openSamples++;fistSamples=0;lastOpenAt=now;if(openSamples>=2)palmSeen=true;}
    else if(pose==2 && palmSeen && now-lastOpenAt<=2000000000L){fistSamples++;if(fistSamples>=2){lightningCandidate=true;gestureReason="낙뢰 동작 확인 · 5초 종료 후 적용";}}
    else {openSamples=0;fistSamples=0;if(p==null || now-lastOpenAt>2000000000L)palmSeen=false;}
  }
  int lightningPose(PVector[] p) {
    if(p==null || PVector.dist(p[0],p[9])<12)return 0;
    int extended=0,folded=0;
    for(int base=5;base<=17;base+=4){
      float angle=angleAt(p[base],p[base+1],p[base+3]);
      float reach=PVector.dist(p[base+3],p[0])/max(1,PVector.dist(p[base+1],p[0]));
      if(angle>155 && reach>1.12)extended++;
      if(angle<150 || reach<1.02)folded++;
    }
    if(extended==4)return 1;
    float palm=PVector.dist(p[0],p[9]);
    boolean thumbFolded=angleAt(p[2],p[3],p[4])<135 || PVector.dist(p[2],p[4])<palm*0.45
      || PVector.dist(p[4],p[9])<palm*0.65;
    return folded==4 && thumbFolded?2:0;
  }
}
