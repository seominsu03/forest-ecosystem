// Procedural display only. Locations use a private seeded RNG so drawing never
// changes simulation randomness, damage, or event timing.
class WildfireEffects {
  final ArrayList<PVector> sites=new ArrayList<PVector>();
  long startStep=Long.MIN_VALUE;
  float centerX,centerY,radius;

  void prepare(DisasterSnapshot fire) {
    if(startStep==fire.startStep && centerX==fire.centerX && centerY==fire.centerY && radius==fire.radius)return;
    startStep=fire.startStep;centerX=fire.centerX;centerY=fire.centerY;radius=fire.radius;sites.clear();
    java.util.Random layout=new java.util.Random(startStep*31+Float.floatToIntBits(centerX)*17L+Float.floatToIntBits(centerY));
    for(int i=0;i<800 && sites.size()<85;i++) {
      float x=centerX+(layout.nextFloat()*2-1)*radius;
      float z=centerY+(layout.nextFloat()*2-1)*radius;
      if(!forestTerrain.isLand(x,z) || sq(x-centerX)+sq(z-centerY)>sq(radius))continue;
      boolean close=false;
      for(PVector other:sites)if(sq(other.x-x)+sq(other.y-z)<sq(2.4f)){close=true;break;}
      if(!close)sites.add(new PVector(x,z,layout.nextFloat()));
    }
  }

  void draw(PGraphics g,DisasterSnapshot fire,long step,String space,ObserverCamera3D camera) {
    if(fire.type!=DisasterType.WILDFIRE || space.equals("cave"))return;
    prepare(fire);
    float seconds=(float)((step-fire.startStep)*EcosystemConfig.STEP_SECONDS);
    float fade=min(1,seconds/0.5f)*min(1,(float)((fire.endStep-step)*EcosystemConfig.STEP_SECONDS)/0.7f);
    g.pushStyle();g.noLights();g.noStroke();g.hint(DISABLE_DEPTH_MASK);
    for(int i=0;i<sites.size();i++) {
      PVector site=sites.get(i);float x=site.x,z=site.y;
      boolean inForest=x>=135 && x<199 && z>=80 && z<145;
      if(space.equals("forest") && !inForest)continue;
      float sx=1,sz=1;
      if(space.equals("forest")){x=map(x,135,199,0,100);z=map(z,80,145,0,60);sx=100.0f/64;sz=60.0f/65;}
      float phase=seconds*7+site.z*TWO_PI;
      float h=(3.2f+site.z*2.8f)*(0.88f+0.12f*sin(phase));
      float w=1.2f+site.z*0.9f;
      float lean=sin(phase*0.8f)*0.35f;
      g.pushMatrix();g.translate(x,-0.2f,z);g.rotateY(atan2(camera.eye.x-x,camera.eye.z-z));
      g.scale(max(sx,sz),1,1);
      flame(g,w,h,lean,color(238,66,15,220*fade));
      flame(g,w*0.72f,h*0.8f,-lean*0.5f,color(255,145,24,240*fade));
      flame(g,w*0.38f,h*0.5f,lean*0.3f,color(255,231,126,250*fade));
      if(i%4==0)for(int puff=0;puff<3;puff++) {
        float u=(seconds*0.24f+site.z+puff/3.0f)%1;
        float rise=4+u*9;
        float spread=1.1f+u*2.4f;
        g.fill(68,65,61,(1-u)*70*fade);
        g.ellipse(sin(u*3+site.z*6)*u*2,-rise,spread,spread*1.25f);
      }
      g.popMatrix();
    }
    g.hint(ENABLE_DEPTH_MASK);g.popStyle();
  }

  void flame(PGraphics g,float w,float h,float lean,int shade) {
    g.fill(shade);g.beginShape();g.vertex(-w*0.5f,0);
    g.bezierVertex(-w*0.9f,-h*0.3f,-w*0.15f,-h*0.55f,lean,-h);
    g.bezierVertex(w*0.2f+lean,-h*0.6f,w*0.9f,-h*0.35f,w*0.5f,0);
    g.bezierVertex(w*0.2f,h*0.12f,-w*0.2f,h*0.12f,-w*0.5f,0);
    g.endShape(CLOSE);
  }
}
