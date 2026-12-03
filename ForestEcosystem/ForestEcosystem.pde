import processing.event.MouseEvent;

Simulation simulation;
SimulationView view;
long previousFrame;

void settings() {
  size(1200, 740);
}

void setup() {
  surface.setTitle("한국 숲 생태계");
  textFont(createFont("Malgun Gothic", 15));
  simulation = new Simulation();
  view = new SimulationView(simulation);
  previousFrame = System.nanoTime();
}

void draw() {
  long now = System.nanoTime();
  simulation.advance((now - previousFrame) / 1e9);
  previousFrame = now;
  view.render(simulation.snapshot());
}

void mousePressed() {
  view.press(mouseX, mouseY);
}

void mouseDragged() {
  view.drag(mouseX, mouseY);
}

void mouseReleased() {
  view.release(mouseX, mouseY);
}

void mouseWheel(MouseEvent event) {
  view.zoom(mouseX, mouseY, event.getCount());
}
