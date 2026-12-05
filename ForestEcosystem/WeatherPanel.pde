// Manual weather controls; no webcam or simulation requests are needed.
class WeatherPanel {
  final WeatherVisuals weather;
  final HandWeatherPanel handPanel;
  boolean open, captured;
  int pressedButton = -1;
  float pressedX, pressedY;
  final float x = 622, y = 76, w = 262, h = 230;

  WeatherPanel(WeatherVisuals weather, HandWeatherController hand) { this.weather = weather; handPanel = new HandWeatherPanel(hand); }

  boolean isOpen() { return open; }

  boolean box(float px, float py, float bx, float by, float bw, float bh) {
    return px >= bx && px < bx + bw && py >= by && py < by + bh;
  }

  boolean contains(float px, float py) {
    return box(px, py, 770, 10, 138, 30) || (open && box(px, py, x, y, w, h));
  }

  int buttonAt(float px, float py) {
    if (box(px, py, 770, 10, 138, 30)) return 0;
    if (!open) return -1;
    if (box(px, py, x + 210, y + 10, 40, 24)) return 1;
    if (box(px, py, x + 14, y + 50, 72, 34)) return 2;
    if (box(px, py, x + 95, y + 50, 72, 34)) return 3;
    if (box(px, py, x + 176, y + 50, 72, 34)) return 5;
    if (box(px, py, x + 14, y + 180, 234, 34)) return 4;
    return -1;
  }

  boolean press(float px, float py) {
    pressedButton = buttonAt(px, py);
    captured = contains(px, py);
    pressedX = px; pressedY = py;
    if (!captured && open) {
      // Closing the popover must not also select an animal or start a map drag.
      open = false; captured = true;
    }
    return captured;
  }

  boolean release(float px, float py) {
    if (!captured) return false;
    captured = false;
    int id = pressedButton; pressedButton = -1;
    if (id < 0 || id != buttonAt(px, py) || dist(px, py, pressedX, pressedY) >= 5) return true;
    if (id == 0) open = !open;
    else if (id == 1) open = false;
    else if (id == 4) { open = false; handPanel.openWindow(); }
    else if (id == 5) { if (canStrike()) weather.source.submit(new SimulationRequest(CommandType.STRIKE_LIGHTNING)); }
    else weather.setRain(id == 3);
    return true;
  }

  void close() { open = false; captured = false; pressedButton = -1; }

  void drawLauncher() {
    pushStyle(); noStroke(); fill(234, 239, 225); rect(770, 10, 138, 30, 4);
    fill(34, 61, 43); textAlign(CENTER, CENTER); textSize(12);
    text("날씨 · " + weather.name() + (weather.transitioning() ? " 전환 중" : ""), 839, 25);
    popStyle();
  }

  boolean canStrike() {
    if (weather.source == null) return false;
    SimulationSnapshot snapshot = weather.source.snapshot();
    return snapshot.state == SimulationState.RUNNING && snapshot.weather == WeatherType.RAIN;
  }
  void option(float bx, String label, boolean selected) {
    noStroke(); fill(selected ? color(209, 172, 74) : color(225, 233, 218));
    rect(bx, y + 50, 72, 34, 4);
    fill(34, 61, 43); textAlign(CENTER, CENTER); textSize(14); text(label, bx + 36, y + 67);
  }

  void draw() {
    if (!open) return;
    pushStyle(); noStroke(); fill(0, 50); rect(x + 4, y + 5, w, h, 6);
    fill(247, 248, 237); rect(x, y, w, h, 6);
    fill(37, 66, 46); textAlign(LEFT, TOP); textSize(16); text("날씨", x + 14, y + 13);
    textSize(11); text("닫기", x + 218, y + 15);
    option(x + 14, "맑음", !weather.raining);
    option(x + 95, "비", weather.raining);
    fill(canStrike() ? color(111,87,159) : color(207,214,200));rect(x+176,y+50,72,34,4);
    fill(canStrike() ? color(255) : color(124,135,119));textAlign(CENTER,CENTER);text("낙뢰",x+212,y+67);
    textAlign(LEFT, TOP); textSize(12); fill(55, 76, 58);
    text(weather.transitioning() ? weather.name() + "으로 전환 중 · " + round(weather.progress() * 100) + "%" : "현재 날씨 · " + weather.name(), x + 14, y + 97);
    fill(215, 224, 206); rect(x + 14, y + 119, 234, 5);
    fill(85, 137, 119); rect(x + 14, y + 119, 234 * weather.progress(), 5);
    fill(75, 92, 73); textSize(11);
    text("1배속 5초 전환 · 일시정지 시 날씨 정지", x + 14, y + 136);
    text("낙뢰 버튼: 비 + 진행 중에 사용 가능", x + 14, y + 154);
    fill(54, 91, 64); rect(x + 14, y + 180, 234, 34, 4);
    fill(255); textAlign(CENTER, CENTER); textSize(13); text("카메라 · 날씨 / 손하트", x + 131, y + 197);
    popStyle();
  }
}
