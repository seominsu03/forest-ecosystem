// 담당 B. 실제 데이터 연결 시 A와 프로그램 진입점의 호출 순서를 맞춘다.
import processing.event.MouseEvent;

final ForestTerrain forestTerrain = new ForestTerrain();
ViewDataSource viewDataSource;
SimulationView simulationView;
SimulationDataSource simulationDataSource;
JoystickCamera joystickCamera;
final EventFocus eventFocus=new EventFocus();

void setup() {
  size(1200, 740, P3D);
  noSmooth();
  surface.setTitle("Forest Ecosystem");
  textFont(createFont("Malgun Gothic", 16));
  frameRate(60);
  MapScene scene = new MapScene();
  simulationView = new SimulationView(this, scene);
  simulationDataSource = new SimulationDataSource();
  connectViewDataSource(simulationDataSource, "실제 시뮬레이션 · 3D 관찰");
  joystickCamera=new JoystickCamera(this);
  if(joystickCamera.autoConnect)joystickCamera.connect();
}

// A가 ViewDataSource를 구현한 어댑터를 전달하면 같은 표시 경로를 사용한다.
void connectViewDataSource(ViewDataSource source, String label) {
  viewDataSource = Objects.requireNonNull(source, "source");
  simulationView.setSourceLabel(label);
}

void draw() {
  if (viewDataSource == simulationDataSource) simulationDataSource.advanceToNow();
  eventFocus.update(viewDataSource,simulationView);
  joystickCamera.update(simulationView.world3D,simulationView.weatherPanel.isOpen() || eventFocus.isActive());
  simulationView.render(viewDataSource.snapshot(), viewDataSource);
}

void mousePressed() {
  if(eventFocus.isActive())return;
  if (mouseButton == LEFT) simulationView.press(mouseX, mouseY);
  else if (mouseButton == RIGHT) simulationView.beginOrbit(mouseX, mouseY);
}

void mouseDragged() {
  if(eventFocus.isActive())return;
  simulationView.drag(mouseX, mouseY);
}

void mouseReleased() {
  if(eventFocus.isActive())return;
  simulationView.release(mouseX, mouseY);
}

void mouseWheel(MouseEvent event) {
  if(eventFocus.isActive()) {
    if(simulationView.camera.contains(mouseX,mouseY))simulationView.world3D.camera.zoom(event.getCount());
    return;
  }
  simulationView.wheel(mouseX, mouseY, event.getCount());
}

void keyPressed() {
  if(eventFocus.isActive()){if(key==ESC)key=0;return;}
  if(key==CODED && keyCode==java.awt.event.KeyEvent.VK_F9) {
    if(joystickCamera!=null)joystickCamera.connect();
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
