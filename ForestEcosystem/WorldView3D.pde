// 단순 입체 모델을 직접 그린다. 외부 모델·라이브러리나 생태 계산 변경 없음.
class WorldView3D {
  final PGraphics canvas;
  final WeatherVisuals weather;
  final WildfireEffects wildfireEffects=new WildfireEffects();
  final RabbitModel3D rabbitModel = new RabbitModel3D();
  final AnimalModels3D animalModels = new AnimalModels3D(rabbitModel);
  int previewIndex;
  int previewStarted;
  final String[] previewNames = {"멧토끼", "대륙밭쥐 · 박쥐 대체 외형", "노루", "고라니", "삵", "담비"};
  final MapScene scene;
  final ObserverCamera3D camera = new ObserverCamera3D();
  final ArrayList<AnimalHit3D> hits = new ArrayList<AnimalHit3D>();
  boolean rabbitPreview;
  long followId = -1;
  boolean firstPerson;
  String beforeFollowArea;
  float beforeFollowX,beforeFollowZ,beforeFollowDistance,beforeFollowYaw,beforeFollowPitch;
  String area = "map";
  String renderedSpace = "map";
  boolean interpolateMovement;
  long renderStep;
  float lightningFlash;
  SimulationNotice observation;
  long heartFocus=-1, activeHeart=-1;
  float heartFaceX,heartFaceY;
  long heartsStarted;

  float savedX, savedZ, savedDistance, savedYaw, savedPitch;
  final ForestInterior forestLayout = new ForestInterior();
  float caveScreenX, caveScreenY, caveScreenZ;

  WorldView3D(MapScene scene, WeatherVisuals weather) {
    this.scene = scene; this.weather = weather;
    canvas = createGraphics(900, 675, P3D);
    canvas.noSmooth();
  }

  void reset() { heartFocus=activeHeart=-1; rabbitPreview = false; followId = -1; area = "map"; camera.reset(); }

  void toggleAnimalPreview() {
    rabbitPreview = !rabbitPreview;
    previewStarted = millis();
  }

  void nextPreview(int direction) {
    previewIndex = (previewIndex + direction + Species.values().length) % Species.values().length;
    previewStarted = millis();
  }

  void follow(long id) {
    if(followId<0) {
      beforeFollowArea=area;beforeFollowX=camera.centerX;beforeFollowZ=camera.centerZ;
      beforeFollowDistance=camera.distance;beforeFollowYaw=camera.yaw;beforeFollowPitch=camera.pitch;
    }
    followId=id;firstPerson=false;camera.trackingReady=false;camera.thirdReady=false;
  }
  void toggleFollowView(){if(followId>=0){firstPerson=!firstPerson;camera.trackingReady=false;}}

  void stopFollowing() { followId = -1; camera.trackingReady = false; }

  void enterArea(String nextArea) {
    if (area.equals("map")) {
      savedX = camera.centerX; savedZ = camera.centerZ; savedDistance = camera.distance;
      savedYaw = camera.yaw; savedPitch = camera.pitch;
    }
    stopFollowing();
    area = nextArea;
    camera.centerX = 50; camera.centerZ = 30; camera.distance = 100;
    camera.yaw = -0.3f; camera.pitch = 0.8f;
  }

  void overview() {
    if(followId>=0 && beforeFollowArea!=null) {
      stopFollowing();area=beforeFollowArea;
      camera.centerX=beforeFollowX;camera.centerZ=beforeFollowZ;camera.distance=beforeFollowDistance;
      camera.yaw=beforeFollowYaw;camera.pitch=beforeFollowPitch;return;
    }
    stopFollowing();
    if (!area.equals("map")) {
      camera.centerX = savedX; camera.centerZ = savedZ; camera.distance = savedDistance;
      camera.yaw = savedYaw; camera.pitch = savedPitch;
    }
    area = "map";
  }

  PVector forestPosition(AnimalSnapshot animal) {
    return new PVector(map(animal.x, 135, 199, 0, 100), map(animal.y, 80, 145, 0, 60));
  }

  CavePlacement placement(long id, List<CavePlacement> positions) {
    for (CavePlacement item : positions) if (item.id == id) return item;
    return null;
  }

  void render(SimulationSnapshot snapshot, List<Long> caveIds,
              List<CavePlacement> positions, long selectedId) {
    renderStep = snapshot.step;
    lightningFlash = 0;
    heartFocus=-1;
    rabbitModel.update(snapshot, positions);
    if (rabbitPreview) {
      hits.clear();
      caveScreenZ = -1;
      canvas.beginDraw();
      canvas.background(221, 225, 212);
      canvas.hint(ENABLE_DEPTH_TEST);
      canvas.perspective(PI / 4, 900.0f / 675, 0.1f, 100);
      Species previewSpecies = Species.values()[previewIndex];
      boolean deerPreview = previewSpecies == Species.ROE_DEER || previewSpecies == Species.WATER_DEER;
      canvas.camera(8.5f, -6.0f, 10.5f, 0, deerPreview ? -1.9f : -1.2f, 0, 0, 1, 0);
      canvas.ambientLight(145, 145, 140);
      canvas.directionalLight(190, 185, 170, -0.5f, 0.8f, -0.4f);
      canvas.noStroke();
      canvas.pushMatrix(); canvas.translate(0, 0.15f, 0);
      canvas.fill(168, 181, 151); canvas.box(12, 0.2f, 9); canvas.popMatrix();
      // Ground markers show contact and travel; the path is preview-only.
      for (int ix=-5; ix<=5; ix++) for (int iz=-3; iz<=3; iz++) {
        canvas.pushMatrix(); canvas.translate(ix, 0.035f, iz);
        canvas.fill(145, 160, 129); canvas.box(0.08f,0.02f,0.08f); canvas.popMatrix();
      }
      float seconds = (millis() - previewStarted) / 1000.0f;
      float travelSpeed = deerPreview ? 1.20f : previewSpecies == Species.MARTEN ? 1.10f
        : previewSpecies == Species.LEOPARD_CAT ? 0.85f : 0.90f;
      float travelAngle = seconds * travelSpeed / 1.6f;
      float px = sin(travelAngle) * 1.6f, pz = cos(travelAngle) * 1.6f;
      float heading = atan2(-sin(travelAngle), cos(travelAngle));
      canvas.pushMatrix(); canvas.translate(px,0,pz); canvas.rotateY(-heading);
      animalModels.preview(canvas, previewSpecies, seconds);
      rememberHeartFace(previewSpecies,-1000-previewIndex,true);
      canvas.popMatrix();
      canvas.endDraw();
      return;
    }
    AnimalSnapshot followed = null;
    for (AnimalSnapshot animal : snapshot.animals) if (animal.id == followId) followed = animal;
    if (followed == null && followId >= 0) overview();
    CavePlacement inside = followed == null ? null : placement(followId, positions);
    String activeSpace = followed == null ? area : inside != null ? "cave"
      : inForest(followed.x, followed.y) ? "forest" : "map";
    renderedSpace = activeSpace;
    interpolateMovement = snapshot.state == SimulationState.RUNNING;
    PVector localPosition = inside != null ? new PVector(inside.x, inside.y)
      : followed != null && activeSpace.equals("forest") ? forestPosition(followed) : null;
    hits.clear();
    canvas.beginDraw();
    canvas.background(activeSpace.equals("cave") ? color(33, 34, 29) : weather.sky());
    canvas.hint(ENABLE_DEPTH_TEST);
    camera.apply(canvas, followed, localPosition, activeSpace, firstPerson);
    if (activeSpace.equals("cave")) {
      canvas.ambientLight(135, 141, 129);
      canvas.directionalLight(205, 203, 177, -.4f, .8f, -.25f);
    } else {
      boolean night = snapshot.step % EcosystemConfig.DAY_STEPS >= EcosystemConfig.DAY_STEPS / 2;
      if (night) {
        canvas.background(lerpColor(color(22,39,65),color(15,25,38),weather.rainAmount));
        canvas.ambientLight(84,96,125); canvas.directionalLight(79,102,139,-.4f,.8f,-.25f);
      } else weather.lights(canvas);
    }
    canvas.noStroke();
    if (activeSpace.equals("cave")) {
      drawCave(snapshot, positions, selectedId);
    } else if (activeSpace.equals("forest")) {
      drawForest(snapshot, caveIds, selectedId);
    } else {
      drawTerrain(snapshot);
      drawWildfire(observation!=null && observation.type==NoticeType.DISASTER_STARTED?observation.disaster:snapshot.disaster);
      for (int i = 0; i < scene.positions.size(); i++) {
        PVector position = scene.positions.get(i);
        drawDecoration(position.x, position.y, scene.kinds.get(i));
      }
      for (PlantSnapshot plant : snapshot.plants) {
        if (plant.active) drawGrass(plant.x, plant.y);
      }
      for (AnimalSnapshot animal : snapshot.animals) {
        if (caveIds.contains(animal.id) || (firstPerson && animal.id == followId)) continue;
        // 외부 관찰에서는 숲 안 개체를 숨기고 동물 시점에서는 같은 공간을 관찰한다.
        if (followId < 0 && inForest(animal.x, animal.y)) continue;
        drawAnimal(animal, animal.x, animal.y, selectedId == animal.id);
        rememberHit(animal, animal.x, animal.y);
      }
      if (followId < 0) {
        for (AnimalSnapshot animal : snapshot.animals) {
          if (animal.id == selectedId && !caveIds.contains(animal.id) && !inForest(animal.x, animal.y)) drawVision(animal);
        }
      }
      caveScreenX = canvas.screenX(forestTerrain.caveX, -4, forestTerrain.cliffBottom + 0.3f);
      caveScreenY = canvas.screenY(forestTerrain.caveX, -4, forestTerrain.cliffBottom + 0.3f);
      caveScreenZ = canvas.screenZ(forestTerrain.caveX, -4, forestTerrain.cliffBottom + 0.3f);
    }
    wildfireEffects.draw(canvas,observation!=null && observation.type==NoticeType.DISASTER_STARTED?observation.disaster:snapshot.disaster,snapshot.step,activeSpace,camera);
    drawLightning(snapshot,activeSpace);
    canvas.endDraw();
  }

  void drawLightning(SimulationSnapshot snapshot,String space) {
    LightningStrike strike=observation!=null && observation.type==NoticeType.LIGHTNING?observation.lightning:snapshot.lightning;
    if(strike==null || space.equals("cave"))return;
    float age=observation!=null && observation.type==NoticeType.LIGHTNING?0.15f:(float)((snapshot.step-strike.step)*EcosystemConfig.STEP_SECONDS);
    if(age<0 || age>=0.6f)return;
    float t=age/0.6f;
    float px=strike.x,pz=strike.y,sx=1,sz=1;
    if(space.equals("forest")) {
      if(!inForest(px,pz))return;
      px=map(px,135,199,0,100);pz=map(pz,80,145,0,60);
      sx=100.0f/64;sz=60.0f/65;
    }
    canvas.pushStyle();canvas.pushMatrix();canvas.translate(px,-0.22f,pz);canvas.scale(sx,1,sz);
    float screenX=canvas.screenX(0,0,0),screenY=canvas.screenY(0,0,0),screenZ=canvas.screenZ(0,0,0);
    if(screenZ>=0 && screenZ<=1 && screenX>=0 && screenX<900 && screenY>=0 && screenY<675)lightningFlash=1-t;
    canvas.noLights();
    // The fixed outer circle is the actual damage radius. The inner ring expands
    // only for presentation and never performs a second damage calculation.
    canvas.noFill();canvas.stroke(190,180,255,(1-t)*210);canvas.strokeWeight(2);
    for(int ring=0;ring<2;ring++) {
      float r=strike.radius*(ring==0?1:t);
      canvas.beginShape();
      for(int i=0;i<=48;i++){float angle=TWO_PI*i/48;canvas.vertex(cos(angle)*r,0,sin(angle)*r);}
      canvas.endShape();
    }
    if(t<0.65f) {
      float[] offsets={0,0.6f,-0.7f,0.45f,-0.4f,0};
      for(int pass=0;pass<2;pass++) {
        canvas.stroke(pass==0?color(166,155,255,190*(1-t)):color(255,255,255,250*(1-t)));
        canvas.strokeWeight(pass==0?5:2);canvas.beginShape();
        for(int i=0;i<offsets.length;i++)canvas.vertex(offsets[i],-22*(1-i/5.0f),0);
        canvas.endShape();
      }
    }
    canvas.popMatrix();canvas.popStyle();
  }

  void rememberHeartFace(Species species,long key,boolean preview) {
    boolean deer=species==Species.ROE_DEER || species==Species.WATER_DEER;
    float faceX=deer?0.95f:species==Species.HARE?0.55f:species==Species.VOLE?0.3f:0.85f;
    float height=deer?2.5f:species==Species.HARE?1.2f:species==Species.VOLE?1.1f:0.95f;
    float px=canvas.screenX(faceX,-height,0),py=canvas.screenY(faceX,-height,0),depth=canvas.screenZ(faceX,-height,0);
    float screenScale=dist(px,py,canvas.screenX(faceX,-height-0.6f,0),canvas.screenY(faceX,-height-0.6f,0));
    if(depth>=0 && depth<=1 && px>=0 && px<900 && py>=0 && py<675 && (preview || screenScale>=8)) {
      heartFocus=key;heartFaceX=px;heartFaceY=py;
    }
  }
  boolean triggerHearts(long target) {
    if(target==-1 || target!=heartFocus)return false;
    activeHeart=target;heartsStarted=System.nanoTime();return true;
  }
  void drawHearts() {
    if(activeHeart==-1 || heartFocus!=activeHeart)return;
    float seconds=(float)((System.nanoTime()-heartsStarted)/1000000000.0);
    if(seconds>=3){activeHeart=-1;return;}
    pushStyle();clip(0,65,900,675);noStroke();
    for(int i=0;i<6;i++){
      float phase=seconds*1.8f+i*1.1f;
      float px=heartFaceX+sin(phase)*28,py=heartFaceY+65-15-seconds*13-i*5;
      fill(244,94+i*7,148+i*5,220*(1-seconds/3));
      pushMatrix();translate(px,py);scale(0.42f+(i%3)*0.08f);beginShape();
      for(int k=0;k<=40;k++){
        float angle=TWO_PI*k/40;
        vertex(16*pow(sin(angle),3),-(13*cos(angle)-5*cos(2*angle)-2*cos(3*angle)-cos(4*angle)));
      }
      endShape(CLOSE);popMatrix();
    }
    noClip();popStyle();
  }

  void drawLightningFlash() {
    if(lightningFlash<=0)return;
    pushStyle();noStroke();fill(230,233,255,lightningFlash*35);rect(0,65,900,675);popStyle();
  }

  void pan(float dx, float dy) {
    camera.pan(dx, dy);
    if (!area.equals("map")) {
      camera.centerX = constrain(camera.centerX, 0, 100);
      camera.centerZ = constrain(camera.centerZ, 0, 60);
    }
  }

  boolean inForest(float x, float y) { return x >= 135 && x < 199 && y >= 80 && y < 145; }

  void block(float x, float z, float height, float w, float depth, int shade) {
    canvas.pushMatrix();
    canvas.translate(x, -height / 2, z);
    canvas.fill(shade);
    canvas.box(w, height, depth);
    canvas.popMatrix();
  }

  void drawWildfire(DisasterSnapshot disaster) {
    if(disaster.type!=DisasterType.WILDFIRE)return;
    canvas.pushStyle();canvas.noLights();canvas.noStroke();canvas.fill(168,79,29,45);
    // A one-unit mesh follows the same land predicate as damage. Water tiles and
    // the cliff are omitted even when a circular fire region overlaps them.
    int minX=max(1,floor(disaster.centerX-disaster.radius));
    int maxX=min(198,ceil(disaster.centerX+disaster.radius));
    int minY=max(31,floor(disaster.centerY-disaster.radius));
    int maxY=min(148,ceil(disaster.centerY+disaster.radius));
    canvas.beginShape(QUADS);
    for(int x=minX;x<=maxX;x++)for(int z=minY;z<=maxY;z++) {
      float cx=x+0.5f,cz=z+0.5f;
      if(!forestTerrain.isLand(cx,cz) || sq(cx-disaster.centerX)+sq(cz-disaster.centerY)>sq(disaster.radius))continue;
      canvas.vertex(x,-0.18f,z);canvas.vertex(x+1,-0.18f,z);
      canvas.vertex(x+1,-0.18f,z+1);canvas.vertex(x,-0.18f,z+1);
    }
    canvas.endShape();canvas.popStyle();
    // Restore scene lighting for the animals drawn after this overlay.
    boolean night=renderStep%EcosystemConfig.DAY_STEPS>=EcosystemConfig.DAY_STEPS/2;
    if(night){canvas.ambientLight(84,96,125);canvas.directionalLight(79,102,139,-.4f,.8f,-.25f);}
    else weather.lights(canvas);
  }

  void drawTerrain(SimulationSnapshot snapshot) {
    // 바닥 판과 물. 타일 경계는 기존 공통 지형과 일치한다.
    canvas.pushMatrix(); canvas.translate(100, 0.5f, 75);
    canvas.fill(99, 131, 66); canvas.box(202, 1, 152); canvas.popMatrix();
    java.util.Random tones = new java.util.Random(415L);
    for (int row = 0; row < 30; row++) {
      for (int column = 0; column < 40; column++) {
        float x = column * 5, z = row * 5;
        canvas.fill(forestTerrain.isWaterTile(column, row)
          ? color(66, 158, 179) : color(111 + tones.nextInt(14), 154 + tones.nextInt(12), 64));
        float h = forestTerrain.isWaterTile(column, row) ? -0.02f : -0.05f;
        canvas.beginShape(QUADS);
        canvas.vertex(x, h, z); canvas.vertex(x + 5, h, z);
        canvas.vertex(x + 5, h, z + 5); canvas.vertex(x, h, z + 5);
        canvas.endShape();
      }
    }
    // 상단 절벽: 넓이가 다른 암석 덩어리와 풀 덮인 윗면.
    for (int i = 0; i < 25; i++) {
      float h = 17 + (i * 7 % 9);
      block(i * 8 + 4, 15, h, 8.1f, 30, color(103 + i % 4 * 6, 108 + i % 3 * 5, 92));
      canvas.pushMatrix();
      canvas.translate(i * 8 + 4, -h - 0.35f, 15);
      canvas.fill(94, 132, 54);
      canvas.box(8.1f, 0.7f, 30);
      canvas.popMatrix();
    }
    // 절벽 앞면에 어두운 동굴 입구를 표시한다.
    canvas.fill(15, 23, 20);
    float x = forestTerrain.caveX, z = forestTerrain.cliffBottom + 0.08f;
    canvas.beginShape();
    canvas.vertex(x - 4, 0, z); canvas.vertex(x - 4, -5, z);
    canvas.vertex(x - 2, -8, z); canvas.vertex(x + 2, -8.5f, z);
    canvas.vertex(x + 4, -5, z); canvas.vertex(x + 4, 0, z);
    canvas.endShape(CLOSE);
  }

  void drawDecoration(float x, float z, int kind) {
    if (kind == 4) {
      canvas.pushMatrix(); canvas.translate(x, -1.2f, z);
      canvas.fill(132, 139, 126); canvas.sphereDetail(5, 3);
      canvas.scale(1.8f, 1, 1.3f); canvas.sphere(1.6f); canvas.popMatrix();
      return;
    }
    if (kind >= 2) {
      canvas.pushMatrix(); canvas.translate(x, -1.1f, z);
      canvas.fill(64, 112, 55); canvas.sphereDetail(6, 4);
      canvas.scale(1.4f, 0.8f, 1); canvas.sphere(kind == 2 ? 1.5f : 2.2f); canvas.popMatrix();
      return;
    }
    block(x, z, 5.5f, 0.9f, 0.9f, color(104, 76, 44));
    if (kind == 0) {
      canvas.pushMatrix(); canvas.translate(x, -6.8f, z);
      canvas.fill(61, 119, 54); canvas.sphereDetail(7, 5);
      canvas.scale(1, 1.3f, 1); canvas.sphere(3.1f); canvas.popMatrix();
    } else {
      for (int tier = 0; tier < 3; tier++) cone(x, z, 3.5f + tier * 2.1f, 3.5f - tier * 0.7f, 4.1f);
    }
  }

  void cone(float x, float z, float baseHeight, float radius, float height) {
    canvas.fill(42, 99 + (int)baseHeight * 2, 56);
    canvas.beginShape(TRIANGLES);
    for (int i = 0; i < 7; i++) {
      float a = TWO_PI * i / 7, b = TWO_PI * (i + 1) / 7;
      canvas.vertex(x + cos(a) * radius, -baseHeight, z + sin(a) * radius);
      canvas.vertex(x, -baseHeight - height, z);
      canvas.vertex(x + cos(b) * radius, -baseHeight, z + sin(b) * radius);
    }
    canvas.endShape();
  }

  void drawGrass(float x, float z) {
    canvas.fill(77, 121, 47);
    canvas.beginShape(TRIANGLES);
    canvas.vertex(x - 0.6f, -0.1f, z); canvas.vertex(x, -1.1f, z); canvas.vertex(x + 0.5f, -0.1f, z);
    canvas.vertex(x, -0.1f, z - 0.5f); canvas.vertex(x, -0.8f, z); canvas.vertex(x, -0.1f, z + 0.5f);
    canvas.endShape();
  }

  float bodyScale(Species species) {
    if (species == Species.VOLE) return 0.5f;
    if (species == Species.HARE) return 0.7f;
    if (species == Species.ROE_DEER || species == Species.WATER_DEER) return 1.25f;
    return 0.85f;
  }

  void drawAnimal(AnimalSnapshot animal, float x, float z, boolean selected) {
    float size = bodyScale(animal.species);
    if (animal.ageSeconds < EcosystemConfig.DAY_SECONDS / 2) size *= 0.65f;
    float direction = animal.directionRadians;
    RabbitGait3D gait = rabbitModel.gaits.get(animal.id);
    if (interpolateMovement && gait != null && gait.moving) {
      float u = constrain((millis() - gait.phaseStarted) / gait.phaseDuration, 0, 1);
      float sx = renderedSpace.equals("forest") ? 100.0f / 64 : 1;
      float sz = renderedSpace.equals("forest") ? 60.0f / 65 : 1;
      x += (lerp(gait.previousX, gait.x, u) - gait.x) * sx;
      z += (lerp(gait.previousZ, gait.z, u) - gait.z) * sz;
      direction = lerp(gait.previousHeading, gait.heading, u);
    }
    canvas.pushMatrix(); canvas.translate(x, 0, z); canvas.rotateY(-direction);
    canvas.scale(size);
    if (animal.species == Species.HARE) rabbitModel.draw(canvas, animal);
    else animalModels.draw(canvas, animal);
    if(selected)rememberHeartFace(animal.species,animal.id,false);
    canvas.popMatrix();
    boolean feeding = animal.lastFedStep >= 0 && renderStep - animal.lastFedStep < 12;
    boolean attacking = animal.lastAttackStep >= 0 && renderStep - animal.lastAttackStep < 8;
    if (selected || attacking || feeding) {
      canvas.noFill();
      canvas.stroke(feeding ? color(193, 255, 124) : attacking ? color(255, 111, 63) : color(255, 234, 126));
      canvas.strokeWeight(0.2f);
      canvas.beginShape();
      for (int i = 0; i <= 32; i++) canvas.vertex(x + cos(TWO_PI * i / 32) * 3, -0.12f, z + sin(TWO_PI * i / 32) * 3);
      canvas.endShape(); canvas.noStroke();
    }
  }

  void localBox(float x, float y, float z, float w, float h, float d) {
    canvas.pushMatrix(); canvas.translate(x, y, z); canvas.box(w, h, d); canvas.popMatrix();
  }

  void drawVision(AnimalSnapshot animal) {
    drawVisionAt(animal, animal.x, animal.y, 1, 1);
  }

  void drawVisionAt(AnimalSnapshot animal, float x, float z, float scaleX, float scaleZ) {
    canvas.fill(67, 128, 165, 55);
    canvas.beginShape(TRIANGLE_FAN);
    canvas.vertex(x, -0.1f, z);
    for (int i = 0; i <= 24; i++) {
      float angle = animal.directionRadians - animal.visionAngleRadians / 2 + animal.visionAngleRadians * i / 24;
      canvas.vertex(x + cos(angle) * animal.visionRange * scaleX, -0.1f,
        z + sin(angle) * animal.visionRange * scaleZ);
    }
    canvas.endShape();
  }

  void drawCave(SimulationSnapshot snapshot, List<CavePlacement> positions, long selectedId) {
    canvas.pushMatrix(); canvas.translate(50, 0.35f, 30);
    canvas.fill(111, 98, 72); canvas.box(100, 0.7f, 60); canvas.popMatrix();
    block(0, 30, 12, 2, 60, color(87, 91, 81));
    block(100, 30, 12, 2, 60, color(87, 91, 81));
    block(50, 0, 12, 100, 2, color(102, 105, 93));
    block(22, 60, 12, 44, 2, color(87, 91, 81));
    block(78, 60, 12, 44, 2, color(87, 91, 81));
    for (CavePlacement item : positions) {
      if (firstPerson && item.id == followId) continue;
      for (AnimalSnapshot animal : snapshot.animals) {
        if (animal.id == item.id) {
          drawAnimal(animal, item.x, item.y, item.id == selectedId);
          rememberHit(animal, item.x, item.y);
          if (animal.id == selectedId && followId < 0) drawVisionAt(animal, item.x, item.y, 1, 1);
          break;
        }
      }
    }
  }

  void drawForest(SimulationSnapshot snapshot, List<Long> caveIds, long selectedId) {
    canvas.pushMatrix(); canvas.translate(50, 0.35f, 30);
    canvas.fill(104, 148, 63); canvas.box(104, 0.7f, 64); canvas.popMatrix();
    for (int i = 0; i < forestLayout.trees.size(); i++) {
      PVector tree = forestLayout.trees.get(i);
      drawDecoration(map(tree.x, 72, 816, 0, 100), map(tree.y, 216, 628, 0, 60), forestLayout.treeKinds.get(i));
    }
    for (PlantSnapshot plant : snapshot.plants) {
      if (plant.active && inForest(plant.x, plant.y)) {
        drawGrass(map(plant.x, 135, 199, 0, 100), map(plant.y, 80, 145, 0, 60));
      }
    }
    for (AnimalSnapshot animal : snapshot.animals) {
      if (!inForest(animal.x, animal.y) || caveIds.contains(animal.id) || (firstPerson && animal.id == followId)) continue;
      PVector local = forestPosition(animal);
      drawAnimal(animal, local.x, local.y, animal.id == selectedId);
      rememberHit(animal, local.x, local.y);
      if (animal.id == selectedId && followId < 0) drawVisionAt(animal, local.x, local.y, 100.0f / 64, 60.0f / 65);
    }
  }

  void rememberHit(AnimalSnapshot animal, float x, float z) {
    float height = 2.1f * bodyScale(animal.species);
    float depth = canvas.screenZ(x, -height, z);
    float sx = canvas.screenX(x, -height, z), sy = canvas.screenY(x, -height, z);
    float span = abs(canvas.screenX(x + 2, -height, z) - canvas.screenX(x - 2, -height, z));
    if (depth >= 0 && depth < 1 && sx >= -30 && sx <= 930 && sy >= -30 && sy <= 705) {
      hits.add(new AnimalHit3D(animal.id, sx, sy, constrain(span * 0.65f, 8, 34), depth));
    }
  }

  long pick(float x, float y) {
    long id = -1; float nearestDepth = Float.POSITIVE_INFINITY;
    for (AnimalHit3D hit : hits) {
      if (dist(x, y - 65, hit.x, hit.y) <= hit.radius && hit.depth < nearestDepth) {
        id = hit.id; nearestDepth = hit.depth;
      }
    }
    return id;
  }

  boolean caveAt(float x, float y) {
    return !rabbitPreview && area.equals("map") && followId < 0 && caveScreenZ >= 0 && caveScreenZ < 1
      && dist(x, y - 65, caveScreenX, caveScreenY) < 25;
  }

  boolean forestAt(float x, float y) {
    if (rabbitPreview || !area.equals("map") || followId >= 0) return false;
    PVector point = camera.groundAt(x, y - 65, 900, 675);
    return point != null && inForest(point.x, point.y);
  }
}

class AnimalHit3D {
  final long id;
  final float x, y, radius, depth;
  AnimalHit3D(long id, float x, float y, float radius, float depth) {
    this.id = id; this.x = x; this.y = y; this.radius = radius; this.depth = depth;
  }
}
