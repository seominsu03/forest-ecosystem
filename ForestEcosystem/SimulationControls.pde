// 담당 B. 설정은 다음 START의 입력이며, 진행 상태는 A의 스냅샷만 따른다.
class SimulationControls {
  int leopardCats = EcosystemConfig.INITIAL_LEOPARD_CATS;
  int martens = EcosystemConfig.INITIAL_MARTENS;
  int reproductionQuarters = 4;
  int pressedButton = -1;
  float pressedX, pressedY;
  SimulationSnapshot snapshot;
  ViewDataSource source;
  String lastRequest = "아직 보낸 요청이 없습니다.";
  final double[] speeds = {0.5, 1.0, 3.0};

  void connect(SimulationSnapshot snapshot, ViewDataSource source) {
    this.snapshot = snapshot;
    this.source = source;
  }

  void clearConnection() {
    pressedButton = -1;
    snapshot = null;
    source = null;
    lastRequest = "아직 보낸 요청이 없습니다.";
  }

  boolean enabled(int id) {
    if(id==16)return snapshot!=null && source!=null
      && (snapshot.state==SimulationState.RUNNING || snapshot.state==SimulationState.PAUSED);
    if(id>=12) {
      if(joystickCamera==null)return false;
      if(id==12)return joystickCamera.connection==null && joystickCamera.ports.length>0;
      if(id==13)return true;
      if(id==14)return joystickCamera.connection==null && joystickCamera.portName.length()>0;
      return id==15 && joystickCamera.connection!=null;
    }
    if (snapshot == null || source == null) return false;
    if (id == 0) return snapshot.state == SimulationState.READY;
    if (id == 1) return snapshot.state == SimulationState.RUNNING
      || snapshot.state == SimulationState.PAUSED;
    if (id == 2) return true;
    if (id >= 3 && id <= 5) return snapshot.state == SimulationState.RUNNING
      || snapshot.state == SimulationState.PAUSED;
    if (snapshot.state != SimulationState.READY) return false;
    if (id == 6) return leopardCats > 0;
    if (id == 7) return leopardCats < 20;
    if (id == 8) return martens > 0;
    if (id == 9) return martens < 20;
    if (id == 10) return reproductionQuarters > 2;
    if (id == 11) return reproductionQuarters < 8;
    return false;
  }

  float buttonX(int id) {
    if(id==16)return 711;
    if(id>=12)return 920+((id-12)%2)*132;
    if (id == 0) return 260;
    if (id == 1) return 340;
    if (id == 2) return 442;
    if (id <= 5) return 540 + (id - 3) * 57;
    return id % 2 == 0 ? 922 : 1136;
  }

  float buttonY(int id) {
    if(id==16)return 10;
    if(id>=12)return 520+((id-12)/2)*38;
    return id <= 5 ? 10 : 220 + ((id - 6) / 2) * 100;
  }

  float buttonWidth(int id) {
    if(id==16 || (id>=3 && id<=5))return 51;
    if(id>=12)return 124;
    if (id == 0) return 72;
    if (id == 1 || id == 2) return 94;
    return id <= 5 ? 64 : 40;
  }

  boolean inside(int id, float x, float y) {
    return x >= buttonX(id) && x < buttonX(id) + buttonWidth(id)
      && y >= buttonY(id) && y < buttonY(id) + 30;
  }

  int buttonAt(float x, float y, boolean settingsVisible) {
    if(inside(16,x,y))return 16;
    for (int id = 0; id < (settingsVisible ? 16 : 6); id++) {
      if (inside(id, x, y)) return id;
    }
    return -1;
  }

  void drawButton(int id, String label, boolean selected) {
    boolean available = enabled(id);
    noStroke();
    fill(!available ? color(207, 214, 200)
      : selected ? color(209, 172, 74) : color(234, 239, 225));
    rect(buttonX(id), buttonY(id), buttonWidth(id), 30, 4);
    fill(available ? color(34, 61, 43) : color(124, 135, 119));
    textSize(13);
    textAlign(CENTER, CENTER);
    text(label, buttonX(id) + buttonWidth(id) / 2, buttonY(id) + 15);
    textAlign(LEFT, TOP);
  }

  String stateName() {
    if (snapshot.state == SimulationState.READY) return "시작 대기";
    if (snapshot.state == SimulationState.RUNNING) return "진행 중";
    if (snapshot.state == SimulationState.PAUSED) return "일시정지";
    return "종료";
  }

  void drawToolbar() {
    drawButton(0, "시작", false);
    drawButton(1, snapshot.state == SimulationState.PAUSED ? "재개" : "일시정지", false);
    drawButton(2, "초기화", false);
    for (int i = 0; i < speeds.length; i++) {
      drawButton(3 + i, speeds[i] + "배", snapshot.speedMultiplier == speeds[i]);
    }
    drawButton(16,"10배",snapshot.speedMultiplier==10.0);
    fill(247, 247, 231);
    textSize(13);
    textAlign(RIGHT, TOP);
    int phaseStep = (int) (snapshot.step % EcosystemConfig.DAY_STEPS);
    boolean night = phaseStep >= EcosystemConfig.DAY_STEPS / 2;
    int cycleSeconds = (int) EcosystemConfig.DAY_SECONDS;
    int remaining = (night ? cycleSeconds : cycleSeconds / 2) - (int) (phaseStep * EcosystemConfig.STEP_SECONDS);
    long day = snapshot.step / EcosystemConfig.DAY_STEPS + 1;
    String phase = (night ? "밤 " : "낮 ") + nf(remaining / 60, 2) + ":" + nf(remaining % 60, 2);
    String disaster = snapshot.disaster.type == DisasterType.DROUGHT ? " · 가뭄"
      : snapshot.disaster.type == DisasterType.WILDFIRE ? " · 산불" : "";
    String clock = snapshot.state == SimulationState.READY ? "" : " · " + day + "일차 · " + phase + disaster;
    text(stateName() + clock, 1182, 12);
    textSize(11);
    text(lastRequest, 1182, 43);
    textAlign(LEFT, TOP);
  }

  void drawSettings() {
    fill(38, 64, 46);
    textAlign(LEFT, TOP);
    textSize(19);
    text("시작 설정", 920, 135);
    textSize(12);
    text("시작 대기에서만 변경할 수 있습니다.", 920, 170);
    String[] labels = {"삵 초기 수", "담비 초기 수", "번식 간격 배율"};
    String[] values = {leopardCats + "마리", martens + "마리",
      nf(reproductionQuarters / 4.0f, 1, 2) + "배"};
    String[] ranges = {"0~20마리 · 2마리 단위", "0~20마리 · 2마리 단위",
      "0.50~2.00배 · 0.25배 단위"};
    for (int row = 0; row < 3; row++) {
      fill(38, 64, 46);
      textSize(14);
      text(labels[row], 920, 197 + row * 100);
      drawButton(6 + row * 2, "−", false);
      drawButton(7 + row * 2, "+", false);
      fill(38, 64, 46);
      textAlign(CENTER, CENTER);
      text(values[row], 1050, 235 + row * 100);
      textAlign(LEFT, TOP);
      textSize(11);
      text(ranges[row], 920, 260 + row * 100);
    }
    fill(80, 96, 75);
    textSize(12);
    textSize(11);
    text("설정은 시작 시 적용 · 초기화해도 보존",920,480);
    fill(38,64,46);textSize(14);text("Arduino 조이스틱 · 115200",920,498);
    if(joystickCamera!=null) {
      String port=joystickCamera.portName.length()==0?"선택 안 함":joystickCamera.portName;
      drawButton(12,port,false);drawButton(13,"목록 새로고침",false);
      drawButton(14,"연결",false);drawButton(15,"연결 해제",false);
      textSize(10);fill(80,96,75);
      text(joystickCamera.statusText(),920,600,260,36);
      text("포트 버튼을 눌러 순서대로 선택합니다.\n연결한 포트는 이 PC에 저장됩니다.\n다음 실행 시 자동 연결을 시도합니다.\n연결 해제하면 자동 연결도 끕니다.\n시리얼 모니터는 닫아 주세요.",920,642);
    }
  }

  boolean press(float x, float y, boolean settingsVisible) {
    pressedButton = buttonAt(x, y, settingsVisible);
    pressedX = x;
    pressedY = y;
    return pressedButton >= 0;
  }

  boolean release(float x, float y, boolean settingsVisible) {
    int id = pressedButton;
    pressedButton = -1;
    if (id < 0) return false;
    if (id == buttonAt(x, y, settingsVisible)
      && dist(x, y, pressedX, pressedY) < 5 && enabled(id)) activate(id);
    return true;
  }

  void activate(int id) {
    if(id==16) {
      source.submit(new SimulationRequest(10.0));
      lastRequest="10배속 요청 전송 · 적용 결과는 상태 표시 확인";
      return;
    }
    if(id>=12) {
      if(id==12)joystickCamera.nextPort();
      else if(id==13)joystickCamera.refreshPorts();
      else if(id==14)joystickCamera.connect();
      else if(id==15)joystickCamera.disconnect();
      return;
    }
    if (id >= 6) {
      if (id == 6) leopardCats -= 2;
      if (id == 7) leopardCats += 2;
      if (id == 8) martens -= 2;
      if (id == 9) martens += 2;
      if (id == 10) reproductionQuarters--;
      if (id == 11) reproductionQuarters++;
      return;
    }
    SimulationRequest request;
    String label;
    if (id == 0) {
      request = new SimulationRequest(new StartSettings(leopardCats, martens,
        reproductionQuarters / 4.0));
      label = "시작";
    } else if (id == 1) {
      boolean paused = snapshot.state == SimulationState.PAUSED;
      request = new SimulationRequest(paused ? CommandType.RESUME : CommandType.PAUSE);
      label = paused ? "재개" : "일시정지";
    } else if (id == 2) {
      request = new SimulationRequest(CommandType.RESET);
      label = "초기화";
    } else {
      request = new SimulationRequest(speeds[id - 3]);
      label = speeds[id - 3] + "배속";
    }
    source.submit(request);
    lastRequest = label + " 요청 전송 · 적용 결과는 상태 표시 확인";
  }
}
