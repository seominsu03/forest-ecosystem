// Original faceted models and display-only gait rigs. +X is forward, -Y is up.
class AnimalModels3D {
  final RabbitModel3D rig;
  final PShape brown, tan, pale, dark, gold, black, pink, white, membrane;
  final PShape wing;
  final AnimalSilhouettes3D silhouettes;
  final java.util.EnumMap<Species, BakedAnimalModel3D> imported = new java.util.EnumMap<Species, BakedAnimalModel3D>(Species.class);

  final java.util.HashMap<Long, ImportedAnimalPose3D> lastImportedPose = new java.util.HashMap<Long, ImportedAnimalPose3D>();
  long importedRun = Long.MIN_VALUE;

  AnimalModels3D(RabbitModel3D rig) {
    this.rig = rig;
    brown = material(color(133, 91, 57), 11);
    tan = material(color(171, 125, 78), 13);
    pale = material(color(206, 190, 153), 17);
    dark = material(color(79, 58, 44), 19);
    gold = material(color(213, 164, 61), 23);
    black = material(color(29, 26, 22), 29);
    pink = material(color(155, 113, 102), 31);
    white = material(color(234, 225, 204), 37);
    membrane = material(color(102, 72, 63), 41);
    wing = createShape(); wing.beginShape(TRIANGLES); wing.noStroke();
    // Wing geometry is shoulder-local: its root stays at (0,0,0) during flaps.
    float[][] rim = {{0.38f,-0.20f,0.16f},{1.0f,-0.15f,2.41f},
      {0.02f,0.07f,2.24f},{-0.80f,0.28f,1.51f},{-0.56f,0.30f,0.34f}};
    for (int i=0; i<rim.length-1; i++) {
      rig.face(wing, new PVector(0,0,0),
        new PVector(rim[i][0],rim[i][1],rim[i][2]),
        new PVector(rim[i+1][0],rim[i+1][1],rim[i+1][2]),
        color(99, 70, 61), new java.util.Random(100+i));
    }
    wing.endShape();
    silhouettes = new AnimalSilhouettes3D(this);
    imported.put(Species.ROE_DEER, new BakedAnimalModel3D("roe_deer"));
    imported.put(Species.WATER_DEER, new BakedAnimalModel3D("water_deer"));
    imported.put(Species.LEOPARD_CAT, new BakedAnimalModel3D("leopard_cat"));
    imported.put(Species.MARTEN, new BakedAnimalModel3D("marten"));
  }

  PShape material(int shade, int seed) { return rig.mesh(1,1,1,12,8,shade,seed); }

  void oval(PGraphics g, PShape shape, float x, float y, float z, float rx, float ry, float rz) {
    g.pushMatrix(); g.translate(x,y,z); g.scale(rx,ry,rz); g.shape(shape); g.popMatrix();
  }

  void link(PGraphics g, PShape shade, float ax, float ay, float az,
            float bx, float by, float bz, float radius) {
    float dx=bx-ax, dy=by-ay, dz=bz-az;
    float length=sqrt(dx*dx+dy*dy+dz*dz);
    if (length<0.0001f) return;
    g.pushMatrix(); g.translate((ax+bx)/2,(ay+by)/2,(az+bz)/2);
    g.rotateY(-atan2(dz,dx)); g.rotateZ(atan2(dy,sqrt(dx*dx+dz*dz)));
    g.scale(length/2+radius*0.35f,radius,radius); g.shape(shade); g.popMatrix();
  }

  float phase(AnimalSnapshot animal) {
    RabbitGait3D gait=rig.gaits.get(animal.id);
    if (gait==null) return 0;
    if (!gait.moving) return gait.phase;
    return lerp(gait.previousPhase,gait.phase,
      constrain((millis()-gait.phaseStarted)/gait.phaseDuration,0,1));
  }

  void draw(PGraphics g, AnimalSnapshot animal) {
    RabbitGait3D gait=rig.gaits.get(animal.id);
    boolean moving=gait!=null && gait.moving;
    BakedAnimalModel3D external = imported.get(animal.species);
    if (external != null && external.available) {
      if (importedRun != rig.runId) { lastImportedPose.clear(); importedRun = rig.runId; }
      lastImportedPose.keySet().retainAll(rig.gaits.keySet());
      ImportedAnimalPose3D previous = lastImportedPose.get(animal.id);
      String clip = external.chooseClip(animal, moving);
      float cycle = moving ? phase(animal) / TWO_PI : 0;
      // Pausing freezes the last visible pose; it must not reset a walking leg to idle.
      if (!rig.running && previous != null) { clip = previous.clip; cycle = previous.cycle; }
      else lastImportedPose.put(animal.id, new ImportedAnimalPose3D(clip, cycle));
      external.draw(g, clip, cycle);
      return;
    }
    pose(g,animal.species,phase(animal),moving?1:0,animal.state==AnimalState.REST);
  }

  String modelStatus(Species species) {
    BakedAnimalModel3D model = imported.get(species);
    if (model == null) return "기존 모델";
    return model.available ? (species == Species.MARTEN ? "외부 페럿 · 제작한 동작" : "외부 모델 · 원본 동작")
      : "외부 모델 누락/오류 · 임시 외형 (콘솔 확인)";
  }

  void preview(PGraphics g, Species species, float seconds) {
    BakedAnimalModel3D external = imported.get(species);
    if (external != null && external.available) {
      external.draw(g, "walk", seconds / external.duration("walk"));
      return;
    }
    float cycle=species==Species.VOLE ? 0.65f : species==Species.MARTEN ? 0.95f : 1.25f;
    if (species==Species.HARE) rig.drawPose(g,seconds*TWO_PI/1.05f,1,false);
    else pose(g,species,seconds*TWO_PI/cycle,1,false);
  }

  void pose(PGraphics g, Species species, float phase, float amount, boolean rest) {
    if (species==Species.VOLE) { bat(g,phase,amount,rest); return; }
    boolean deer=species==Species.ROE_DEER || species==Species.WATER_DEER;
    boolean marten=species==Species.MARTEN;
    float bob=amount*(deer ? 0.025f : 0.035f)*(1-cos(phase*2));
    g.pushMatrix(); g.translate(0,-bob+(rest ? (deer?0.65f:0.18f):0),0);
    if (deer) deer(g,species,phase,amount,rest,bob);
    else carnivore(g,marten,phase,amount,rest,bob);
    g.popMatrix();
  }

  // Foot stays at ground level through stance; only the return stroke lifts it.
  // Two-bone IK bends the knee instead of swinging a single rigid leg.
  void leg(PGraphics g, PShape shade, float hipX, float hipY, float z,
           float cycle, float amount, float length, float thickness, float stride,
           float bob, boolean rear, boolean rest, boolean hoof) {
    float t=((cycle/TWO_PI)%1+1)%1;
    float footX=0, lift=0;
    if (t<0.64f) footX=lerp(stride,-stride,t/0.64f);
    else {
      float u=(t-0.64f)/0.36f;
      float ease=u*u*(3-2*u);
      footX=lerp(-stride,stride,ease); lift=sin(PI*u)*length*0.20f;
    }
    footX*=amount; lift*=amount;
    float tx=hipX+footX, ty=-0.13f+bob-lift;
    if (rest) ty=hipY+length*0.45f;
    float dx=tx-hipX, dy=ty-hipY;
    float distance=sqrt(dx*dx+dy*dy);
    float reach=length*0.98f;
    if (distance>reach) { dx*=reach/distance; dy*=reach/distance; tx=hipX+dx; ty=hipY+dy; distance=reach; }
    distance=max(distance,0.001f);
    float bend=sqrt(max(0,sq(length/2)-sq(distance/2)))*(rear?-1:1);
    float kx=hipX+dx/2+dy/distance*bend;
    float ky=hipY+dy/2-dx/distance*bend;
    // Full upper-leg muscle overlaps the torso; rounded joints close the tapered links.
    oval(g,shade,hipX,hipY-0.04f,z,thickness*1.55f,length*0.23f,thickness*1.45f);
    link(g,shade,hipX,hipY,z,kx,ky,z,thickness*1.20f);
    oval(g,shade,kx,ky,z,thickness*1.16f,thickness*1.16f,thickness*1.16f);
    link(g,shade,kx,ky,z,tx,ty,z,thickness*0.95f);
    oval(g,shade,tx,ty,z,thickness*0.96f,thickness*0.96f,thickness*0.96f);
    oval(g,hoof?dark:shade,tx+0.08f,ty,z,hoof?0.20f:0.27f,0.14f,thickness*1.32f);
  }

  void deer(PGraphics g, Species species, float phase, float amount, boolean rest, float bob) {
    silhouettes.deer(g,species,phase,amount,rest,bob);
  }

  void carnivore(PGraphics g, boolean marten, float phase, float amount, boolean rest, float bob) {
    silhouettes.carnivore(g,marten,phase,amount,rest,bob);
  }

  void bat(PGraphics g, float phase, float amount, boolean rest) {
    g.pushMatrix();
    // Visual substitute only: its map position remains the ground-based VOLE position.
    g.translate(0,amount>0? -0.40f-0.045f*sin(phase*2):0,0);
    oval(g,brown,-0.10f,-0.73f,0,0.54f,0.33f,0.30f);
    oval(g,brown,0.43f,-0.88f,0,0.30f,0.29f,0.25f);
    oval(g,pink,0.68f,-0.84f,0,0.08f,0.065f,0.12f);
    for (int side=-1;side<=1;side+=2) {
      oval(g,dark,0.29f,-1.17f,side*0.17f,0.12f,0.29f,0.095f);
      oval(g,pink,0.31f,-1.18f,side*0.235f,0.07f,0.20f,0.018f);
      oval(g,black,0.57f,-0.94f,side*0.20f,0.05f,0.06f,0.025f);
      // Root joint overlaps the body and is never transformed by the wing flap.
      oval(g,brown,-0.10f,-0.74f,side*0.18f,0.19f,0.18f,0.17f);
      g.pushMatrix();
      g.translate(-0.10f,-0.74f,side*0.18f);
      g.scale(1,1,side);
      float flap=amount*(0.46f*sin(phase)+0.10f*sin(phase*2-0.4f));
      g.rotateX(flap);
      if (amount==0 || rest) { g.rotateY(-0.9f); g.scale(0.8f,1,0.38f); }
      g.shape(wing);
      link(g,dark,0,0,0,1.0f,-0.15f,2.41f,0.045f);
      link(g,dark,0,0,0,0.02f,0.07f,2.24f,0.032f);
      link(g,dark,0,0,0,-0.80f,0.28f,1.51f,0.032f);
      g.popMatrix();
      link(g,dark,-0.48f,-0.58f,side*0.15f,-0.7f,-0.18f,side*0.22f,0.05f);
    }
    g.popMatrix();
  }
}

class ImportedAnimalPose3D {
  final String clip;
  final float cycle;
  ImportedAnimalPose3D(String clip, float cycle) { this.clip = clip; this.cycle = cycle; }
}
