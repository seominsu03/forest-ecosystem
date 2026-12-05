// 담당 B. 실제 데이터 연결 시 A와 프로그램 진입점의 호출 순서를 맞춘다.
import processing.event.MouseEvent;
import processing.serial.Serial;

final ForestTerrain forestTerrain = new ForestTerrain();
ViewDataSource viewDataSource;
SimulationView simulationView;
SimulationDataSource simulationDataSource;
ArduinoControls arduinoControls;

void setup() {
  size(1200, 740, P3D);
  noSmooth();
  surface.setTitle("Forest Ecosystem");
  textFont(createFont("Malgun Gothic", 16));
  frameRate(60);
  MapScene scene = new MapScene();
  simulationView = new SimulationView(this, scene);
  simulationDataSource = new SimulationDataSource();
  arduinoControls = new ArduinoControls();
  connectViewDataSource(simulationDataSource, "실제 시뮬레이션 · 3D 관찰");
}

// A가 ViewDataSource를 구현한 어댑터를 전달하면 같은 표시 경로를 사용한다.
void connectViewDataSource(ViewDataSource source, String label) {
  viewDataSource = Objects.requireNonNull(source, "source");
  simulationView.setSourceLabel(label);
}

void draw() {
  if (viewDataSource == simulationDataSource) simulationDataSource.advanceToNow();
  simulationView.controls.connect(viewDataSource.snapshot(), viewDataSource);
  arduinoControls.poll(simulationView.controls);
  SimulationSnapshot snapshot = viewDataSource.snapshot();
  simulationView.render(snapshot, viewDataSource);
}

// 손 인식 결과는 draw()에서 새 입력이 확정될 때 한 번 전달한다.
boolean submitFromVideo(SimulationRequest request) {
  if (!simulationView.controls.videoEnabled) return false;
  SimulationState state = viewDataSource.snapshot().state;
  boolean accepted = request.type == CommandType.SET_WEATHER && state != SimulationState.FINISHED
    || request.type == CommandType.STRIKE_LIGHTNING && state == SimulationState.RUNNING;
  if (accepted) viewDataSource.submit(request);
  return accepted;
}

void mousePressed() {
  if (mouseButton == LEFT) simulationView.press(mouseX, mouseY);
  else if (mouseButton == RIGHT) simulationView.beginOrbit(mouseX, mouseY);
}

void mouseDragged() {
  simulationView.drag(mouseX, mouseY);
}

void mouseReleased() {
  simulationView.release(mouseX, mouseY);
}

void mouseWheel(MouseEvent event) {
  simulationView.wheel(mouseX, mouseY, event.getCount());
}

void keyPressed() {
  if (key == CODED && keyCode == java.awt.event.KeyEvent.VK_F8) {
    arduinoControls.nextPort(simulationView.controls);
    return;
  }
  if (key == ESC) {
    // Processing의 기본 Esc 종료 동작을 취소한다.
    key = 0;
    if (simulationView != null) simulationView.closeInterior();
    return;
  }
  if ((key == 't' || key == 'T') && simulationView != null) {
    simulationView.world3D.toggleAnimalPreview();
    return;
  }
  if (key == CODED && simulationView != null && simulationView.world3D.rabbitPreview) {
    if (keyCode == LEFT) simulationView.world3D.nextPreview(-1);
    else if (keyCode == RIGHT) simulationView.world3D.nextPreview(1);
    return;
  }
  if (key == 'r' || key == 'R') simulationView.resetCamera();
}
