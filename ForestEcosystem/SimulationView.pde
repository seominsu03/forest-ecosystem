class SimulationView {
  private static final int MAP_WIDTH = 848;
  private static final int TOP = 58;
  private final Simulation simulation;
  private final Camera2D camera = new Camera2D();
  private final PopulationHistory history = new PopulationHistory();
  private final String[] names = {"멧토끼", "대륙밭쥐", "노루", "고라니", "삵", "담비"};
  private final int[] colors = {#F2E4C7, #A9D9D0, #F9C674, #D8A88F, #FA8C72, #CBAAF4};
  private final String[] actions = {"이동", "풀 탐색", "추격", "공격", "도망", "섭식", "휴식"};
  private final String[] tabs = {"개체 수", "피라미드", "개체 정보"};
  private final double[] speeds = {0.5, 1.0, 3.0};
  private int tab, lastMouseX, lastMouseY;
  private int cats, martens;
  private double interval;
  private long selectedId;
  private boolean draggingMap, dragged;

  SimulationView(Simulation simulation) {
    this.simulation = simulation;
    StartSettings defaults = simulation.defaultStartSettings();
    cats = defaults.initialLeopardCats;
    martens = defaults.initialMartens;
    interval = defaults.reproductionIntervalMultiplier;
    camera.reset(MAP_WIDTH, height - TOP);
  }

  void render(SimulationSnapshot snapshot) {
    history.update(simulation.initialPopulation(), simulation.drainPopulationEvents());
    background(#142621);
    drawMap(snapshot);
    drawPyramid(snapshot, 15, TOP + 15, 268);
    drawToolbar(snapshot);
    drawSidebar(snapshot);
  }

  private void drawMap(SimulationSnapshot snapshot) {
    boolean night = snapshot.step % EcosystemConfig.DAY_STEPS >= EcosystemConfig.DAY_STEPS / 2;
    clip(0, TOP, MAP_WIDTH, height - TOP);
    pushMatrix();
    translate(camera.x, TOP + camera.y);
    scale(camera.scale);
    noStroke();
    fill(night ? #233945 : #55784D);
    rect(0, 0, snapshot.mapWidth, snapshot.mapHeight);

    fill(night ? #304952 : #64865A);
    for (int row = 0; row < 15; row++) {
      for (int column = 0; column < 20; column++) {
        if ((row + column) % 2 == 0) rect(column * 10, row * 10, 10, 10);
      }
    }
    fill(night ? #7AAE82 : #AFDA7B);
    for (PlantSnapshot plant : snapshot.plants) {
      if (!plant.active) continue;
      triangle(plant.x - 0.7f, plant.y + 0.5f, plant.x, plant.y - 0.9f, plant.x + 0.7f, plant.y + 0.5f);
    }
    if (snapshot.disaster.type == DisasterType.WILDFIRE) {
      fill(#FF6837, 120);
      circle(snapshot.disaster.centerX, snapshot.disaster.centerY, snapshot.disaster.radius * 2);
    }
    for (AnimalSnapshot animal : snapshot.animals) drawAnimal(animal, snapshot.step);
    popMatrix();
    noClip();
  }

  private void drawAnimal(AnimalSnapshot animal, long step) {
    pushMatrix();
    translate(animal.x, animal.y);
    float radius = animal.ageSeconds < 1 ? 0.72f : 1.15f;
    noStroke();
    if (animal.lastAttackStep >= 0 && step - animal.lastAttackStep < 8) {
      fill(#FF674E, 175);
      circle(0, 0, 5.8f);
    }
    if (animal.lastFedStep >= 0 && step - animal.lastFedStep < 12) {
      fill(#E5F78D, 175);
      circle(0, 0, 4.6f);
    }
    if (animal.id == selectedId) {
      noFill();
      stroke(#FFFFFF);
      strokeWeight(0.35f);
      circle(0, 0, 5.5f);
      noStroke();
    }
    rotate(animal.directionRadians);
    fill(colors[animal.species.ordinal()]);
    circle(0, 0, radius * 2);
    triangle(radius * 0.5f, -0.65f, radius + 0.85f, 0, radius * 0.5f, 0.65f);
    popMatrix();
  }

  private void drawPyramid(SimulationSnapshot snapshot, int x, int y, int w) {
    int herbivores = 0;
    int predators = 0;
    for (Species species : Species.values()) {
      int count = snapshot.populationCounts.get(species);
      if (species.ordinal() < 4) herbivores += count;
      else predators += count;
    }
    noStroke();
    fill(#132820, 243);
    rect(x, y, w, 158, 10);
    label("먹이사슬", x + 12, y + 12, #F5F4DF, 14);
    int center = x + 35;
    fill(#FA8C72);
    triangle(center, y + 37, center - 11, y + 69, center + 11, y + 69);
    fill(#F9C674);
    quad(center - 12, y + 72, center + 12, y + 72, center + 22, y + 107, center - 22, y + 107);
    fill(#AFDA7B);
    quad(center - 23, y + 110, center + 23, y + 110, center + 32, y + 141, center - 32, y + 141);
    label("포식자 " + predators + "마리", x + 74, y + 34, #FA8C72, 13);
    label(countLabel(snapshot, 4) + "  " + countLabel(snapshot, 5), x + 74, y + 51, #F5F4DF, 12);
    label("초식동물 " + herbivores + "마리", x + 74, y + 70, #F9C674, 13);
    label(countLabel(snapshot, 0) + "  " + countLabel(snapshot, 1), x + 74, y + 87, #F5F4DF, 12);
    label(countLabel(snapshot, 2) + "  " + countLabel(snapshot, 3), x + 74, y + 103, #F5F4DF, 12);
    label("1차 생산자  풀 ∞", x + 74, y + 125, #AFDA7B, 13);
  }

  private String countLabel(SimulationSnapshot snapshot, int index) {
    return names[index] + " " + snapshot.populationCounts.get(Species.values()[index]);
  }

  private void drawToolbar(SimulationSnapshot snapshot) {
    noStroke();
    fill(#11241D);
    rect(0, 0, width, TOP);
    String play = snapshot.state == SimulationState.READY ? "시작" :
      snapshot.state == SimulationState.RUNNING ? "일시정지" :
      snapshot.state == SimulationState.PAUSED ? "재개" : "종료됨";
    button(play, 14, 13, 88, true);
    button("초기화", 108, 13, 70, false);
    for (int index = 0; index < speeds.length; index++) {
      button((float) speeds[index] + "×", 202 + index * 60, 13, 54, snapshot.speedMultiplier == speeds[index]);
    }
    int phaseSeconds = (int) (snapshot.simulationSeconds() % EcosystemConfig.DAY_SECONDS);
    boolean night = phaseSeconds >= 120;
    int remaining = night ? 240 - phaseSeconds : 120 - phaseSeconds;
    String clock = (snapshot.step / EcosystemConfig.DAY_STEPS + 1) + "일차  "
      + (night ? "밤" : "낮") + "  " + nf(remaining / 60, 2) + ":" + nf(remaining % 60, 2);
    label(snapshot.state == SimulationState.READY ? "시작 대기" : clock, 405, 19, #F5F4DF, 16);
    String disaster = snapshot.disaster.type == DisasterType.DROUGHT ? "가뭄" :
      snapshot.disaster.type == DisasterType.WILDFIRE ? "산불" : "재해 없음";
    label(disaster, 585, 22, #DAB993, 13);
    label("드래그 이동  ·  휠 확대/축소", 918, 20, #B3C7B9, 14);
  }

  private void drawSidebar(SimulationSnapshot snapshot) {
    noStroke();
    fill(#20352D);
    rect(MAP_WIDTH, TOP, width - MAP_WIDTH, height - TOP);
    for (int index = 0; index < tabs.length; index++) {
      button(tabs[index], MAP_WIDTH + 14 + index * 110, TOP + 14, 104, tab == index);
    }
    if (tab == 0) drawGraph(snapshot);
    else if (tab == 1) drawPyramid(snapshot, MAP_WIDTH + 16, 128, 320);
    else drawSelection(snapshot);
    if (snapshot.state == SimulationState.READY) drawSettings();
  }

  private void drawGraph(SimulationSnapshot snapshot) {
    int x = MAP_WIDTH + 32;
    int top = 155;
    int w = 288;
    int h = 230;
    int peak = 1;
    int[] counts = new int[names.length];
    if (history.initial != null) {
      for (Species species : Species.values()) {
        int index = species.ordinal();
        counts[index] = history.initial.populationCounts.get(species);
        peak = max(peak, counts[index]);
      }
      int[] totals = counts.clone();
      for (PopulationEvent event : history.events) {
        int index = event.species.ordinal();
        totals[index] += event.delta();
        peak = max(peak, totals[index]);
      }
    }
    stroke(#638171);
    line(x, top, x, top + h);
    line(x, top + h, x + w, top + h);
    label(peak + "마리", x, top - 23, #B3C7B9, 12);
    label("0", x - 15, top + h - 7, #B3C7B9, 12);
    if (history.initial != null) {
      long end = Math.max(1L, snapshot.step);
      int[] previousX = new int[names.length];
      for (int index = 0; index < names.length; index++) previousX[index] = x;
      for (PopulationEvent event : history.events) {
        int index = event.species.ordinal();
        int eventX = x + (int) (event.step * (double) w / end);
        int oldY = top + h - h * counts[index] / peak;
        counts[index] += event.delta();
        int newY = top + h - h * counts[index] / peak;
        stroke(colors[index]);
        line(previousX[index], oldY, eventX, oldY);
        line(eventX, oldY, eventX, newY);
        previousX[index] = eventX;
      }
      for (int index = 0; index < counts.length; index++) {
        stroke(colors[index]);
        int y = top + h - h * counts[index] / peak;
        line(previousX[index], y, x + w, y);
      }
    }
    label("경과 " + (int) snapshot.simulationSeconds() + "초", x, top + h + 12, #B3C7B9, 12);
    for (int index = 0; index < names.length; index++) {
      label(countLabel(snapshot, index), x + index % 2 * 144, 430 + index / 2 * 23, colors[index], 14);
    }
  }

  private void drawSelection(SimulationSnapshot snapshot) {
    for (AnimalSnapshot animal : snapshot.animals) {
      if (animal.id != selectedId) continue;
      int x = MAP_WIDTH + 26;
      label(names[animal.species.ordinal()] + "  #" + animal.id, x, 135, colors[animal.species.ordinal()], 21);
      label((animal.sex == Sex.FEMALE ? "암컷" : "수컷") + "  ·  " + actions[animal.state.ordinal()], x, 172, #F5F4DF, 15);
      label("체력 " + round(animal.health) + " / " + round(animal.maxHealth), x, 210, #F5F4DF, 15);
      label("에너지 " + round(animal.energy), x, 238, #F5F4DF, 15);
      label("지구력 " + round(animal.stamina), x, 266, #F5F4DF, 15);
      label("나이 " + nf((float) (animal.ageSeconds / EcosystemConfig.DAY_SECONDS), 1, 2) + "일", x, 294, #F5F4DF, 15);
      return;
    }
    label(selectedId == 0 ? "지도에서 동물을 선택하세요." : "선택한 동물이 사망했습니다.",
      MAP_WIDTH + 26, 135, #B3C7B9, 15);
  }

  private void drawSettings() {
    label("시작 설정", MAP_WIDTH + 24, 523, #F5F4DF, 16);
    String[] values = {"삵  " + cats + "마리", "담비  " + martens + "마리",
      "번식 간격  " + nf((float) interval, 1, 2) + "×"};
    for (int index = 0; index < values.length; index++) {
      int y = 554 + index * 45;
      label(values[index], MAP_WIDTH + 24, y + 6, #F5F4DF, 14);
      button("−", MAP_WIDTH + 214, y, 42, false);
      button("+", MAP_WIDTH + 266, y, 42, false);
    }
  }

  private void button(String title, int x, int y, int w, boolean active) {
    noStroke();
    fill(active ? #BDE198 : #355147);
    rect(x, y, w, 32, 6);
    fill(active ? #142621 : #F5F4DF);
    textAlign(CENTER, CENTER);
    textSize(14);
    text(title, x + w / 2f, y + 15);
  }

  private void label(String title, float x, float y, int ink, int size) {
    fill(ink);
    textSize(size);
    textAlign(LEFT, TOP);
    text(title, x, y);
  }

  void press(int x, int y) {
    lastMouseX = x;
    lastMouseY = y;
    dragged = false;
    draggingMap = overMap(x, y);
  }

  void drag(int x, int y) {
    if (!draggingMap) return;
    if (x != lastMouseX || y != lastMouseY) dragged = true;
    camera.pan(x - lastMouseX, y - lastMouseY);
    lastMouseX = x;
    lastMouseY = y;
  }

  void release(int x, int y) {
    if (dragged) return;
    if (draggingMap && overMap(x, y)) {
      selectAt(x, y);
    } else if (y < TOP) {
      toolbarClick(x, y);
    } else if (x >= MAP_WIDTH) {
      sidebarClick(x, y);
    }
  }

  void zoom(int x, int y, float amount) {
    if (overMap(x, y)) camera.zoomAt(x, y - TOP, amount);
  }

  private boolean overMap(int x, int y) {
    return x >= 0 && x < MAP_WIDTH && y >= TOP && y < height
      && !inside(x, y, 15, TOP + 15, 268, 158);
  }

  private boolean inside(int x, int y, int left, int top, int w, int h) {
    return x >= left && x < left + w && y >= top && y < top + h;
  }

  private void selectAt(int x, int y) {
    float best = 12 * 12;
    long id = 0;
    for (AnimalSnapshot animal : simulation.snapshot().animals) {
      float dx = camera.x + animal.x * camera.scale - x;
      float dy = TOP + camera.y + animal.y * camera.scale - y;
      float distance = dx * dx + dy * dy;
      if (distance >= best) continue;
      best = distance;
      id = animal.id;
    }
    selectedId = id;
    if (id != 0) tab = 2;
  }

  private void toolbarClick(int x, int y) {
    SimulationState state = simulation.snapshot().state;
    if (inside(x, y, 14, 13, 88, 32)) {
      switch (state) {
        case READY:
          simulation.applyRequest(new SimulationRequest(new StartSettings(cats, martens, interval)));
          break;
        case RUNNING: simulation.applyRequest(new SimulationRequest(CommandType.PAUSE)); break;
        case PAUSED: simulation.applyRequest(new SimulationRequest(CommandType.RESUME)); break;
        default: break;
      }
      previousFrame = System.nanoTime();
    }
    if (inside(x, y, 108, 13, 70, 32)) {
      simulation.applyRequest(new SimulationRequest(CommandType.RESET));
      selectedId = 0;
      camera.reset(MAP_WIDTH, height - TOP);
    }
    for (int index = 0; index < speeds.length; index++) {
      if (inside(x, y, 202 + index * 60, 13, 54, 32)) {
        simulation.applyRequest(new SimulationRequest(speeds[index]));
      }
    }
  }

  private void sidebarClick(int x, int y) {
    for (int index = 0; index < tabs.length; index++) {
      if (inside(x, y, MAP_WIDTH + 14 + index * 110, TOP + 14, 104, 32)) tab = index;
    }
    if (simulation.snapshot().state != SimulationState.READY) return;
    for (int index = 0; index < 3; index++) {
      int top = 554 + index * 45;
      int delta = 0;
      if (inside(x, y, MAP_WIDTH + 214, top, 42, 32)) delta = -1;
      if (inside(x, y, MAP_WIDTH + 266, top, 42, 32)) delta = 1;
      if (index == 0) cats = constrain(cats + 2 * delta, 0, 20);
      if (index == 1) martens = constrain(martens + 2 * delta, 0, 20);
      if (index == 2) interval = constrain((float) interval + 0.25f * delta, 0.5f, 2);
    }
  }
}
