// 담당 B. 완료된 스냅샷을 읽어서 그린다.
class SimulationView {
  final Camera2D camera = new Camera2D(0, 65, 900, 675, 200, 150);
  final MapScene scene;
  final WorldView3D world3D;
  final AnimalSelectionAudio selectionAudio;
  final WeatherVisuals weather = new WeatherVisuals();
  final WeatherPanel weatherPanel;
  final HandWeatherController handWeather;
  boolean pressedFollow;
  boolean pressedBack;
  boolean pressedPyramid;
  boolean orbiting;
  final CaveScene cave = new CaveScene();
  final ForestInterior forestInterior = new ForestInterior();
  List<Long> caveIds = Collections.emptyList();
  boolean cavePressed;
  final AnimalSprites animalSprites = new AnimalSprites();
  final String[] speciesNames = {"멧토끼", "대륙밭쥐", "노루", "고라니", "삵", "담비"};
  final int[] speciesColors = {
    color(245, 236, 208), color(130, 108, 88), color(219, 150, 79),
    color(173, 110, 61), color(98, 122, 160), color(239, 187, 49)
  };
  final PopulationHistory history = new PopulationHistory();
  final EventTimeline timeline = new EventTimeline(speciesNames);
  final PopulationDashboard dashboard = new PopulationDashboard(speciesNames, speciesColors);
  final SimulationControls controls = new SimulationControls();
  ViewDataSource currentSource;
  SimulationState displayedState;
  int selectedTab = 0;
  int pressedTab = -1;
  SimulationSnapshot latest;
  long selectedId = -1;
  long displayedRun = -1;
  String sourceLabel = "";
  boolean pressed;
  boolean dragged;
  float pressX;
  float pressY;
  float lastDragX;
  float lastDragY;

  SimulationView(PApplet parent, MapScene scene) {
    this.scene = scene;
    parent.registerMethod("dispose",timeline);
    world3D = new WorldView3D(scene, weather);
    selectionAudio = new AnimalSelectionAudio(parent);
    handWeather = new HandWeatherController(parent, weather);
    handWeather.world = world3D;
    weatherPanel = new WeatherPanel(weather, handWeather);
  }

  void setSourceLabel(String label) {
    selectionAudio.stop();
    sourceLabel = label;
    world3D.reset();
    cave.open = false;
    forestInterior.open = false;
    cavePressed = false;
    controls.clearConnection();
    displayedState = null;
    selectedId = -1;
    displayedRun = -1;
    history.clear();
  }

  void render(SimulationSnapshot snapshot, ViewDataSource source) {
    latest = Objects.requireNonNull(snapshot, "snapshot");
    currentSource = source;
    weather.source = source;
    handWeather.connect(source,snapshot);
    timeline.update(snapshot,source);
    caveIds = source instanceof CaveDataSource
      ? ((CaveDataSource)source).caveAnimalIds() : Collections.<Long>emptyList();
    cave.placements = source instanceof CaveDataSource
      ? ((CaveDataSource)source).cavePlacements() : Collections.<CavePlacement>emptyList();
    controls.connect(snapshot, source);
    if (snapshot.state == SimulationState.READY) history.clear();
    else history.update(snapshot, source);
    if (snapshot.state == SimulationState.READY && displayedState != SimulationState.READY) {
      selectedId = -1;
      cave.open = false;
      forestInterior.open = false;
      cavePressed = false;
      pressed = false;
      pressedTab = -1;
      controls.pressedButton = -1;
      history.clear();
      camera.reset();
      world3D.reset();
      orbiting = false;
      pressedFollow = false;
      pressedBack = false;
      pressedPyramid = false;
    }
    displayedState = snapshot.state;
    if (displayedRun != snapshot.runId) {
      selectionAudio.stop();
      selectedId = -1;
      cave.open = false;
      forestInterior.open = false;
      cavePressed = false;
      pressed = false;
      camera.reset();
      world3D.reset();
      orbiting = false;
      pressedFollow = false;
      pressedBack = false;
      pressedPyramid = false;
      displayedRun = snapshot.runId;
    }
    if (camera.mapWidth != snapshot.mapWidth || camera.mapHeight != snapshot.mapHeight) {
      camera.setMapSize(snapshot.mapWidth, snapshot.mapHeight);
    }
    AnimalSnapshot selected = selectedAnimal();
    weather.update(snapshot);
    weatherPanel.handPanel.updateWindow();
    synchronized(handWeather) { handWeather.update(); }
    world3D.render(snapshot, caveIds, cave.placements, selectedId);
    background(232, 237, 228);
    // 3D는 별도 버퍼에 그리고 정보·버튼은 깊이 판정 없이 화면에 올린다.
    hint(DISABLE_DEPTH_TEST);
    pushStyle();
    imageMode(CORNER);
    noTint();
    image(world3D.canvas, 0, 65);
    if (!world3D.rabbitPreview && !world3D.renderedSpace.equals("cave")) weather.overlay(65, 900, 675);
    world3D.drawLightningFlash();
    world3D.drawHearts();
    if (world3D.rabbitPreview) {
      noStroke(); fill(33, 59, 43, 225); rect(18, 78, 760, 76, 5);
      fill(250, 247, 231); textSize(14); textAlign(LEFT, TOP);
      text("동물 동작 미리보기  " + (world3D.previewIndex + 1) + "/6 · "
        + world3D.previewNames[world3D.previewIndex], 30, 87);
      textSize(11); text("← 이전 · 다음 →  |  T 또는 Esc 닫기 · 실제 생태 상태와 무관한 동작 시연", 30, 111);
      text(world3D.animalModels.modelStatus(Species.values()[world3D.previewIndex]), 30, 131);
    }
    drawHeader(snapshot);
    if(!eventFocus.isActive())timeline.drawToast(snapshot.step);
    drawPanel(selected);
    if (!world3D.area.equals("map") || world3D.followId >= 0) {
      noStroke(); fill(238, 242, 225); rect(768, 78, 116, 31, 4);
      fill(38, 64, 46); textSize(12); textAlign(CENTER, CENTER);
      text(world3D.followId>=0?"원래 시점 · Esc":"전체 보기 · Esc", 826, 93); textAlign(LEFT, TOP);
    }
    cave.drawInterior(snapshot, caveIds, animalSprites, selectedId);
    forestInterior.draw(snapshot, caveIds, scene, animalSprites, selectedId);
    if(!eventFocus.isActive())timeline.drawExtinctionNotice();
    eventFocus.draw(timeline);
    weatherPanel.draw();
    popStyle();
  }

  void drawAnimal(AnimalSnapshot animal) {
    int index = animal.species.ordinal();
    if (!animalSprites.draw(animal)) {
    pushMatrix();
    translate(animal.x, animal.y);
    rotate(animal.directionRadians);
    stroke(42, 56, 41);
    strokeWeight(1 / camera.pixelsPerUnit());
    fill(speciesColors[index]);
    ellipse(0, 0, 2.8f, 1.9f);
    ellipse(1.25f, 0, 1.2f, 1.2f);
    if (animal.species == Species.HARE) {
      line(1.1f, -0.4f, 1.9f, -0.9f);
      line(1.1f, 0.4f, 1.9f, 0.9f);
    }
    if (index >= 4) line(-1.1f, 0, -2.2f, 0.4f);
    popMatrix();
    }
    if (animal.id == selectedId) {
      noFill();
      stroke(255, 255, 245);
      strokeWeight(2 / camera.pixelsPerUnit());
      ellipse(animal.x, animal.y, 10.2f, 10.2f);
    }
  }

  void drawVision(AnimalSnapshot animal) {
    noStroke();
    fill(40, 89, 138, 25);
    arc(animal.x, animal.y, animal.visionRange * 2, animal.visionRange * 2,
        animal.directionRadians - animal.visionAngleRadians / 2,
        animal.directionRadians + animal.visionAngleRadians / 2, PIE);
  }

  void drawHeader(SimulationSnapshot snapshot) {
    noStroke();
    fill(33, 59, 43);
    rect(0, 0, width, 65);
    fill(247, 247, 231);
    textAlign(LEFT, TOP);
    textSize(20);
    text(world3D.followId >= 0 ? (world3D.firstPerson?"동물 · 1인칭 관찰":"동물 · 3인칭 관찰") : world3D.area.equals("cave") ? "동굴 · 3D 관찰"
      : world3D.area.equals("forest") ? "숲 내부 · 3D 관찰" : "한국 숲 · 3D 관찰", 20, 10);
    textSize(11);
    text(world3D.followId >= 0 ? (world3D.firstPerson ? "1인칭 · 아래 버튼으로 3인칭 전환 · Esc 원래 시점" : "우클릭/조이스틱 회전 · 휠 거리 · Esc 복귀")
      : "왼쪽 이동 · 오른쪽 회전 · 휠 확대 · T 동물 미리보기", 20, 43);
    controls.drawToolbar();
    dashboard.drawSmallPyramid(snapshot);
    weatherPanel.drawLauncher();
  }

  void drawPanel(AnimalSnapshot selected) {
    noStroke();
    fill(249, 248, 240);
    rect(900, 65, 300, 675);
    fill(38, 64, 46);
    textAlign(LEFT, TOP);
    dashboard.drawTabs(selectedTab);
    if (selectedTab == 1) {
      dashboard.drawGraph(history, latest);
      return;
    }
    if (selectedTab == 2) {
      dashboard.drawPyramid(latest);
      return;
    }
    if (selectedTab == 4) { timeline.draw(); return; }
    if (selectedTab == 3) {
      controls.drawSettings();
      fill(80, 96, 75);
      textSize(10);
      text(sourceLabel, 920, 716);
      return;
    }
    textSize(13);
    if (selected == null) {
      text("지도에서 동물을 클릭하세요.", 920, 134);
    } else {
      textSize(18);
      text(speciesNames[selected.species.ordinal()] + "  #" + selected.id, 920, 123);
      textSize(13);
      text("성별  " + (selected.sex == Sex.MALE ? "수컷" : "암컷"), 920, 157);
      text("행동  " + actionName(selected.state), 920, 181);
      statBar("체력", selected.health, selected.maxHealth, 220, color(172, 81, 67));
      statBar("에너지", selected.energy, selected.maxEnergy, 265, color(185, 144, 52));
      float hunger = max(0, selected.maxEnergy - constrain(selected.energy, 0, selected.maxEnergy));
      statBar("배고픔", hunger, selected.maxEnergy, 310, color(205, 113, 65));
      statBar("지구력", selected.stamina, selected.maxStamina, 355, color(65, 135, 114));
      fill(38, 64, 46);
      text("나이 / 수명  " + nf((float)(selected.ageSeconds / EcosystemConfig.DAY_SECONDS), 1, 1)
          + " / " + nf((float)(selected.lifespanSeconds / EcosystemConfig.DAY_SECONDS), 1, 1) + "일", 920, 407);
      text("기본 / 질주 속도  " + selected.baseSpeed + " / " + selected.sprintSpeed, 920, 435);
      text("감지 거리  " + selected.visionRange, 920, 463);
      text("시야각  " + round(degrees(selected.visionAngleRadians)) + "°", 920, 491);
      text("지도 위치  " + nf(selected.x, 1, 1) + ", " + nf(selected.y, 1, 1), 920, 519);
    }
    fill(38, 64, 46);
    textSize(14);
    text("그래프 색상", 920, 555);
    for (int i = 0; i < speciesNames.length; i++) {
      int column = i % 2;
      int row = i / 2;
      fill(speciesColors[i]);
      stroke(90, 100, 80);
      ellipse(930 + column * 140, 594 + row * 28, 12, 12);
      noStroke();
      fill(38, 64, 46);
      textSize(12);
      text(speciesNames[i], 945 + column * 140, 585 + row * 28);
    }
    textSize(12);
    fill(91, 101, 87);
    String note = selected == null ? "지도에서 동물을 선택하세요."
      : (cave.open || forestInterior.open ? "표시 이미지: " + animalSprites.substituteName(selected.species)
        : "입체 모델 · " + speciesNames[selected.species.ordinal()]);
    if (selected != null) {
      note += caveIds.contains(selected.id) ? " · 동굴 안" : "";
    }
    if(joystickCamera!=null) {
      textSize(10);fill(joystickCamera.fresh()?color(55,106,73):color(146,102,60));
      text(joystickCamera.statusText(),920,653);
      textSize(12);fill(91,101,87);
    }
    text(note, 920, 672);
    drawFollowButton(selected);
  }

  void statBar(String label, float value, float maximum, float y, int barColor) {
    textAlign(LEFT, TOP);
    fill(38, 64, 46);
    text(label + "  " + nf(value, 1, 0) + " / " + nf(maximum, 1, 0), 920, y);
    fill(223, 226, 214);
    rect(920, y + 23, 258, 9, 4);
    fill(barColor);
    float fraction = maximum > 0 ? constrain(value / maximum, 0, 1) : 0;
    rect(920, y + 23, 258 * fraction, 9, 4);
  }

  String actionName(AnimalState state) {
    String[] labels = {"탐색", "먹이로 이동", "추격", "공격", "도망", "섭식", "휴식"};
    return labels[state.ordinal()];
  }

  private void selectAnimal(long id) {
    selectedId = id;
    AnimalSnapshot animal = selectedAnimal();
    if (animal == null) return;
    selectedTab = 0;
    selectionAudio.play(animal.species);
  }

  AnimalSnapshot selectedAnimal() {
    for (AnimalSnapshot animal : latest.animals) {
      if (animal.id == selectedId) return animal;
    }
    if (selectedId >= 0) selectionAudio.stop();
    selectedId = -1;
    return null;
  }

  boolean followButtonAt(float x, float y) {
    return selectedTab == 0 && x >= 920 && x < 1178 && y >= 699 && y < 730;
  }

  void drawFollowButton(AnimalSnapshot selected) {
    noStroke();
    fill(selected == null ? color(216, 221, 207) : color(54, 91, 64));
    rect(920, 699, 258, 31, 4);
    fill(selected == null ? color(115, 125, 108) : color(255));
    textAlign(CENTER, CENTER);
    textSize(13);
    text(world3D.followId >= 0 ? (world3D.firstPerson?"3인칭으로 보기":"1인칭으로 보기") : "선택한 동물 가까이 보기", 1049, 714);
    textAlign(LEFT, TOP);
  }

  void resetCamera() {
    world3D.reset();
    camera.reset();
  }

  void beginOrbit(float x, float y) {
    if (weatherPanel.isOpen() || weatherPanel.contains(x, y) || overMapLabel(x, y) || !camera.contains(x, y) || cave.open || forestInterior.open || (world3D.followId >= 0 && world3D.firstPerson)) return;
    orbiting = true;
    pressed = false;
    lastDragX = x;
    lastDragY = y;
  }

  boolean backButtonAt(float x, float y) {
    return (!world3D.area.equals("map") || world3D.followId >= 0)
      && x >= 768 && x < 884 && y >= 78 && y < 109;
  }

  void press(float x, float y) {
    if (weatherPanel.press(x, y)) {
      pressed = false; dragged = false; orbiting = false;
      pressedFollow = false; pressedBack = false; pressedPyramid = false;
      pressedTab = -1; cavePressed = false; controls.pressedButton = -1;
      return;
    }
    if(selectedTab==4 && timeline.press(x,y)) {
      pressed=false;dragged=false;orbiting=false;pressedTab=-1;
      pressedFollow=pressedBack=pressedPyramid=cavePressed=false;controls.pressedButton=-1;
      return;
    }
    if (dashboard.smallPyramidHeaderAt(x, y)) {
      pressedPyramid = true;
      pressed = false; dragged = false; pressedTab = -1;
      pressedBack = false; pressedFollow = false; cavePressed = false;
      pressX = x; pressY = y;
      return;
    }
    if (backButtonAt(x, y)) {
      pressedBack = true;
      pressX = x; pressY = y;
      pressed = false;
      return;
    }
    if (followButtonAt(x, y)) {
      pressedFollow = true;
      pressX = x; pressY = y;
      pressed = false;
      pressedTab = -1;
      return;
    }
    if ((cave.open || forestInterior.open) && camera.contains(x, y)) {
      cavePressed = true;
      pressed = false;
      pressedTab = -1;
      pressX = x;
      pressY = y;
      return;
    }
    if (controls.press(x, y, selectedTab == 3)) {
      pressed = false;
      pressedTab = -1;
      return;
    }
    pressedTab = dashboard.tabAt(x, y);
    pressed = camera.contains(x, y) && !overMapLabel(x, y);
    dragged = false;
    pressX = lastDragX = x;
    pressY = lastDragY = y;
  }

  void drag(float x, float y) {
    if (orbiting) {
      if(world3D.followId>=0 && !world3D.firstPerson)world3D.camera.orbitFollow(x-lastDragX,y-lastDragY);
      else world3D.camera.orbit(x - lastDragX, y - lastDragY);
      lastDragX = x; lastDragY = y;
      return;
    }
    if (!pressed || world3D.followId >= 0) return;
    if (!dragged && dist(x, y, pressX, pressY) < 5) return;
    dragged = true;
    world3D.pan(x - lastDragX, y - lastDragY);
    lastDragX = x;
    lastDragY = y;
  }

  void release(float x, float y) {
    if (weatherPanel.release(x, y)) return;
    if (timeline.release(x,y)) return;
    if (pressedPyramid) {
      pressedPyramid = false;
      if (dashboard.smallPyramidHeaderAt(x, y) && dist(x, y, pressX, pressY) < 5) {
        dashboard.smallPyramidExpanded = !dashboard.smallPyramidExpanded;
      }
      pressed = false;
      return;
    }
    if (pressedBack) {
      pressedBack = false;
      pressedPyramid = false;
      if (backButtonAt(x, y) && dist(x, y, pressX, pressY) < 5) world3D.overview();
      return;
    }
    if (orbiting) { orbiting = false; return; }
    if (pressedFollow) {
      pressedFollow = false;
      if (followButtonAt(x, y) && dist(x, y, pressX, pressY) < 5) {
        if (world3D.followId >= 0) world3D.toggleFollowView();
        else if (latest != null && selectedAnimal() != null) {
          world3D.follow(selectedId);
          cave.open = false;
          forestInterior.open = false;
        }
      }
      return;
    }
    if (cavePressed) {
      cavePressed = false;
      if (dist(x, y, pressX, pressY) < 5) {
        if (cave.closeAt(x, y) && cave.closeAt(pressX, pressY)) {
          cave.open = false;
          forestInterior.open = false;
        } else if (forestInterior.open) {
          long clicked = forestInterior.animalAt(x, y, latest, caveIds);
          if (clicked >= 0) selectAnimal(clicked);
        } else {
          long clicked = cave.animalAt(x, y, caveIds);
          if (clicked >= 0) selectAnimal(clicked);
        }
      }
      return;
    }
    // 클릭 직전 최신 상태로 요청 가능 여부를 다시 판단한다.
    if (currentSource != null) controls.connect(currentSource.snapshot(), currentSource);
    if (controls.release(x, y, selectedTab == 3)) {
      pressed = false;
      return;
    }
    if (pressedTab >= 0) {
      if (pressedTab == dashboard.tabAt(x, y) && dist(x, y, pressX, pressY) < 5) {
        selectedTab = pressedTab;
      }
      pressedTab = -1;
      pressed = false;
      return;
    }
    if (pressed && !dragged && dist(x, y, pressX, pressY) >= 5) {
      drag(x, y);
    }
    if (pressed && !dragged && camera.contains(x, y) && latest != null) {
      if (world3D.followId >= 0) { pressed = false; return; }
      long clickedAnimal = world3D.pick(x, y);
      if (clickedAnimal >= 0) {
        selectAnimal(clickedAnimal);
      } else if (world3D.caveAt(x, y)) {
        world3D.enterArea("cave");
        selectedId = -1;
      } else if (world3D.forestAt(x, y)) {
        world3D.enterArea("forest");
        selectedId = -1;
      } else selectedId = -1;
    }
    pressed = false;
  }

  boolean overMapLabel(float x, float y) {
    return dashboard.smallPyramidContains(x, y);
  }

  void closeInterior() {
    if (weatherPanel.isOpen()) {
      weatherPanel.close(); pressed = false; orbiting = false;
      return;
    }
    if (world3D.rabbitPreview) { world3D.rabbitPreview = false; return; }
    if (world3D.followId >= 0 || !world3D.area.equals("map")) world3D.overview();
    if (forestInterior.open) forestInterior.open = false;
    else if (cave.open) cave.open = false;
    pressedPyramid = false;
    // 내부를 누른 채 Esc를 눌렀을 때 지도에 클릭이 이어지지 않도록 취소한다.
    cavePressed = false;
    pressedFollow = false;
    pressedBack = false;
    orbiting = false;
    pressed = false;
    pressedTab = -1;
    controls.pressedButton = -1;
  }

  void wheel(float x, float y, float count) {
    if (selectedTab == 4 && x >= 900 && y >= 112) { timeline.wheel(count); return; }
    if (weatherPanel.isOpen() || weatherPanel.contains(x, y) || overMapLabel(x, y)) return;
    if (!cave.open && !forestInterior.open && camera.contains(x,y)) {
      if(world3D.followId>=0 && !world3D.firstPerson)world3D.camera.zoomFollow(count);
      else if(world3D.followId<0)world3D.camera.zoom(count);
    }
  }
}
