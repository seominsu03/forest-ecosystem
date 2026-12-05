// 담당 B. 실제 데이터 연결 시 A와 프로그램 진입점의 호출 순서를 맞춘다.
import processing.event.MouseEvent;

final ForestTerrain forestTerrain = new ForestTerrain();
ViewDataSource viewDataSource;
SimulationView simulationView;
SimulationDataSource simulationDataSource;

void setup() {
  size(1200, 740, P3D);
  noSmooth();
  surface.setTitle("Forest Ecosystem");
  textFont(createFont("Malgun Gothic", 16));
  frameRate(60);
  MapScene scene = new MapScene();
  simulationView = new SimulationView(this, scene);
  simulationDataSource = new SimulationDataSource();
  connectViewDataSource(simulationDataSource, "실제 시뮬레이션 · 이동과 풀 섭취");
}

// A가 ViewDataSource를 구현한 어댑터를 전달하면 같은 표시 경로를 사용한다.
void connectViewDataSource(ViewDataSource source, String label) {
  viewDataSource = Objects.requireNonNull(source, "source");
  simulationView.setSourceLabel(label);
}

void draw() {
  if (viewDataSource == simulationDataSource) simulationDataSource.advanceToNow();
  simulationView.render(viewDataSource.snapshot(), viewDataSource);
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
