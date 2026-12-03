// Continuous cross-section meshes for the four species revised against approved concepts.
class AnimalSilhouettes3D {
  final AnimalModels3D parts;
  final PShape catBody, martenBody, deerBody, catHead, martenHead, deerHead;
  final PShape deerNeck, catTail, martenTail, catEar, martenEar, deerEar;

  AnimalSilhouettes3D(AnimalModels3D parts) {
    this.parts=parts;
    // Section: x, centerY, vertical radius, width radius. This creates a single skin.
    catBody=skin(new float[][]{{-1.55f,0.02f,.04f,.04f},{-1.30f,0,.40f,.36f},
      {-.92f,-.02f,.48f,.42f},{-.42f,.04f,.37f,.32f},{.05f,.01f,.42f,.38f},
      {.55f,-.04f,.49f,.41f},{.92f,-.13f,.32f,.28f},{1.10f,-.17f,.16f,.18f}},0);
    martenBody=skin(new float[][]{{-1.68f,0,.08f,.09f},{-1.35f,0,.36f,.34f},
      {-.90f,0,.39f,.36f},{-.35f,.015f,.34f,.31f},{.20f,0,.34f,.31f},
      {.65f,-.03f,.35f,.32f},{1.05f,-.12f,.27f,.25f},{1.25f,-.17f,.16f,.18f}},1);
    deerBody=skin(new float[][]{{-1.43f,0,.10f,.12f},{-1.23f,-.01f,.54f,.46f},
      {-.85f,-.04f,.64f,.55f},{-.30f,.01f,.57f,.50f},{.25f,0,.60f,.52f},
      {.68f,-.03f,.64f,.49f},{.99f,-.06f,.44f,.32f},{1.11f,-.10f,.22f,.22f}},2);
    catHead=skin(new float[][]{{-.36f,0,.17f,.19f},{-.15f,-.03f,.35f,.32f},
      {.14f,-.01f,.34f,.32f},{.35f,.10f,.23f,.25f},{.57f,.14f,.13f,.16f},
      {.63f,.13f,.08f,.11f}},3);
    martenHead=skin(new float[][]{{-.30f,0,.19f,.20f},{-.07f,-.01f,.28f,.27f},
      {.20f,.02f,.25f,.24f},{.40f,.10f,.16f,.17f},{.63f,.13f,.09f,.11f}},4);
    deerHead=skin(new float[][]{{-.34f,0,.15f,.17f},{-.14f,0,.33f,.27f},
      {.18f,.05f,.29f,.26f},{.48f,.19f,.18f,.21f},{.73f,.24f,.12f,.15f}},5);
    deerNeck=skin(new float[][]{{-.30f,.10f,.39f,.32f},{-.02f,-.10f,.44f,.31f},
      {.20f,-.39f,.38f,.26f},{.37f,-.65f,.29f,.22f},{.50f,-.76f,.21f,.18f}},2);
    catTail=skin(new float[][]{{-1.65f,.12f,.025f,.025f},{-1.45f,.10f,.095f,.095f},
      {-1.10f,.05f,.12f,.12f},{-.75f,0,.13f,.13f},{-.35f,-.01f,.14f,.14f},
      {0,0,.14f,.14f}},6);
    martenTail=skin(new float[][]{{-1.90f,.16f,.025f,.025f},{-1.65f,.12f,.15f,.16f},
      {-1.25f,.06f,.25f,.25f},{-.80f,0,.28f,.27f},{-.35f,-.02f,.25f,.25f},
      {0,0,.19f,.20f}},4);
    catEar=skin(new float[][]{{-.18f,0,.02f,.025f},{-.08f,-.10f,.16f,.11f},
      {.04f,-.15f,.20f,.12f},{.14f,-.12f,.11f,.08f},{.18f,-.08f,.02f,.02f}},3);
    martenEar=parts.rig.mesh(.15f,.16f,.10f,10,7,color(92,65,46),301);
    deerEar=skin(new float[][]{{-.12f,0,.025f,.03f},{0,-.17f,.19f,.11f},
      {.07f,-.39f,.23f,.095f},{.13f,-.59f,.12f,.06f},{.16f,-.68f,.015f,.02f}},2);
  }

  int paint(int style, float x, float angle, int row, int col) {
    float underside=cos(angle);
    int shade=color(161,115,72);
    if (style==0 || style==3) {
      shade=underside>.55f ? color(202,185,149) : color(166,132,88);
      if (style==0 && underside<.65f) {
        float stripe=x*3.5f+(col%3)*.33f;
        float spot=abs(stripe-round(stripe));
        if (spot<.21f && col%3!=0) shade=color(64,47,34);
      }
      if (style==3 && underside<0 && col%3==0) shade=color(68,48,34);
    } else if (style==1) {
      shade=color(103,69,45);
      if (x>.60f && underside>-.12f) shade=color(216,163,62);
    } else if (style==2 || style==5) {
      shade=underside>.5f ? color(190,163,119) : color(163,111,64);
      if (style==2 && x< -1.26f) shade=color(213,197,164);
    } else if (style==4) shade=color(84,59,44);
    else if (style==6) shade=row%2==0?color(66,48,34):color(161,127,82);
    float delta=((row*17+col*11)%7)-3;
    return color(constrain(red(shade)+delta,0,255),constrain(green(shade)+delta,0,255),
      constrain(blue(shade)+delta,0,255));
  }

  PShape skin(float[][] sections, int style) {
    PShape result=createShape(); result.beginShape(TRIANGLES); result.noStroke();
    int sides=16;
    for (int i=0;i<sections.length-1;i++) for (int j=0;j<sides;j++) {
      PVector a=ring(sections[i],j,sides), b=ring(sections[i+1],j,sides);
      PVector c=ring(sections[i+1],j+1,sides), d=ring(sections[i],j+1,sides);
      float angle=TWO_PI*(j+.5f)/sides;
      PVector outward=new PVector(0,cos(angle),sin(angle));
      result.fill(paint(style,(a.x+b.x)/2,angle,i,j));
      triangle(result,a,b,c,outward); triangle(result,a,c,d,outward);
    }
    for (int end=0;end<2;end++) {
      float[] section=sections[end==0?0:sections.length-1];
      PVector center=new PVector(section[0],section[1],0);
      result.fill(paint(style,section[0],0,0,0));
      for (int j=0;j<sides;j++) triangle(result,center,ring(section,j,sides),ring(section,j+1,sides),
        new PVector(end==0?-1:1,0,0));
    }
    result.endShape(); return result;
  }

  PVector ring(float[] section,int index,int sides) {
    float a=TWO_PI*index/sides;
    return new PVector(section[0],section[1]+cos(a)*section[2],sin(a)*section[3]);
  }

  void triangle(PShape target,PVector a,PVector b,PVector c,PVector outward) {
    PVector normal=PVector.sub(b,a).cross(PVector.sub(c,a));
    if (normal.magSq()<.00000001f) return;
    if (normal.dot(outward)<0) { PVector swap=b;b=c;c=swap;normal.mult(-1); }
    normal.normalize();target.normal(normal.x,normal.y,normal.z);
    target.vertex(a.x,a.y,a.z);target.vertex(b.x,b.y,b.z);target.vertex(c.x,c.y,c.z);
  }

  void place(PGraphics g,PShape shape,float x,float y,float z) { parts.rig.part(g,shape,x,y,z); }

  void deer(PGraphics g, Species species,float phase,float amount,boolean rest,float bob) {
    boolean roe=species==Species.ROE_DEER;
    place(g,deerBody,-.10f,-1.94f,0);
    for(int side=-1;side<=1;side+=2) {
      float offset=side<0?0:PI;
      parts.leg(g,parts.brown,-.96f,-1.58f,side*.39f,phase+offset,amount,1.65f,.18f,.36f,bob,true,rest,true);
      parts.leg(g,parts.brown,.64f,-1.59f,side*.37f,phase+offset+PI/2,amount,1.66f,.16f,.35f,bob,false,rest,true);
    }
    parts.oval(g,parts.pale,-1.47f,-1.94f,0,.12f,.20f,.18f);
    g.pushMatrix();g.translate(.65f,-2.02f,0);g.rotateZ(sin(phase*2)*amount*.016f+(rest?.10f:0));
    place(g,deerNeck,0,0,0);place(g,deerHead,.49f,-.87f,0);
    parts.oval(g,parts.dark,1.20f,-.63f,0,.075f,.105f,.14f);
    for(int side=-1;side<=1;side+=2) {
      g.pushMatrix();g.translate(.35f,-1.10f,side*.20f);g.rotateX(side*.55f);
      g.scale(1,roe?.88f:1.05f,1);place(g,deerEar,0,0,0);
      parts.oval(g,parts.pink,.06f,-.38f,side*.085f,.10f,.22f,.015f);g.popMatrix();
      parts.oval(g,parts.black,.72f,-.93f,side*.24f,.065f,.083f,.027f);
      parts.oval(g,parts.white,.74f,-.96f,side*.263f,.017f,.021f,.01f);
      if(roe) {
        float z=side*.16f;
        parts.link(g,parts.tan,.33f,-1.13f,z,.21f,-1.78f,z*1.5f,.06f);
        parts.link(g,parts.tan,.25f,-1.51f,z*1.3f,.48f,-1.72f,z*1.8f,.04f);
        parts.link(g,parts.tan,.23f,-1.65f,z*1.4f,.03f,-1.86f,z*1.8f,.035f);
      } else parts.link(g,parts.white,1.05f,-.52f,side*.13f,1.00f,-.34f,side*.14f,.022f);
    }
    g.popMatrix();
  }

  void carnivore(PGraphics g,boolean marten,float phase,float amount,boolean rest,float bob) {
    float y=marten?-.84f:-1.02f;
    PShape coat=marten?parts.brown:parts.tan;
    place(g,marten?martenBody:catBody,0,y,0);
    for(int side=-1;side<=1;side+=2) {
      float offset=side<0?0:PI;
      float hipY=marten?-.70f:-.88f;
      float length=marten?.75f:.94f;
      parts.leg(g,coat,marten?-1.12f:-1.04f,hipY,side*.31f,phase+offset,amount,length,.19f,.25f,bob,true,rest,false);
      parts.leg(g,coat,.66f,hipY,side*.30f,phase+offset+PI/2,amount,length,.17f,.26f,bob,false,rest,false);
    }
    g.pushMatrix();g.translate(marten?-1.59f:-1.48f,y+.03f,0);
    g.rotateY(sin(phase-.6f)*amount*.17f);g.rotateZ(-.04f);
    place(g,marten?martenTail:catTail,0,0,0);g.popMatrix();
    g.pushMatrix();g.translate(marten?1.21f:1.04f,y-.23f,0);
    g.rotateZ(sin(phase*2-.5f)*amount*.018f+(rest?.10f:0));
    place(g,marten?martenHead:catHead,0,0,0);
    parts.oval(g,parts.black,.64f,.13f,0,.045f,.055f,.095f);
    for(int side=-1;side<=1;side+=2) {
      g.pushMatrix();g.translate(-.11f,-.24f,side*.22f);
      if(marten) place(g,martenEar,0,0,0);
      else {g.rotateX(side*.18f);place(g,catEar,0,0,0);}
      parts.oval(g,parts.pink,0,-.055f,side*.08f,.075f,.08f,.018f);g.popMatrix();
      parts.oval(g,parts.gold,.23f,-.06f,side*.267f,.075f,.075f,.028f);
      parts.oval(g,parts.black,.25f,-.06f,side*.291f,.022f,.055f,.012f);
      parts.oval(g,parts.white,.27f,-.084f,side*.302f,.016f,.018f,.008f);
      if(!marten) {
        parts.link(g,parts.dark,.04f,-.22f,side*.24f,.23f,-.15f,side*.28f,.025f);
        parts.link(g,parts.pale,.11f,.11f,side*.29f,.45f,.18f,side*.20f,.038f);
      }
    }
    g.popMatrix();
  }
}
