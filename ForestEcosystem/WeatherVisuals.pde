// Shared visual weather state. Inputs (manual / future hand gesture) call setRain.
// No disaster state or ecosystem values are changed.
class WeatherVisuals {
  float rainAmount, transitionFrom, transitionTarget;
  long updatedAt = System.nanoTime();
  float time, transitionElapsed, clockMultiplier = 1;
  boolean raining, inTransition;
  ViewDataSource source;

  void setRain(boolean value) {
    if (source != null) {
      source.submit(new SimulationRequest(value ? WeatherType.RAIN : WeatherType.CLEAR));
      applyTarget(source.snapshot().weather == WeatherType.RAIN);
    }
  }

  void applyTarget(boolean value) {
    if (raining == value) return;
    advance(); // Retarget from the currently visible amount.
    transitionFrom = rainAmount; transitionTarget = value ? 1 : 0;
    transitionElapsed = 0; inTransition = true; raining = value;
  }

  void update(SimulationSnapshot snapshot) {
    advance();
    applyTarget(snapshot.weather == WeatherType.RAIN);
    // READY permits weather preview before Start. Pause / end freeze visual weather.
    clockMultiplier = snapshot.state == SimulationState.READY ? 1
      : snapshot.state == SimulationState.RUNNING ? (float)snapshot.speedMultiplier : 0;
  }

  void advance() {
    long now = System.nanoTime();
    float dt = max(0, (float)((now - updatedAt) / 1000000000.0)) * clockMultiplier;
    time += dt;
    updatedAt = now;
    if (!inTransition) return;
    transitionElapsed += dt;
    float t = constrain(transitionElapsed / 5, 0, 1);
    t = t * t * (3 - 2 * t);
    rainAmount = lerp(transitionFrom, transitionTarget, t);
    if (transitionElapsed >= 5) inTransition = false;
  }

  String name() { return raining ? "비" : "맑음"; }

  boolean transitioning() { return inTransition; }

  float progress() {
    return inTransition ? constrain(transitionElapsed / 5, 0, 1) : 1;
  }

  int sky() { return lerpColor(color(157, 201, 218), color(83, 100, 117), rainAmount); }

  void lights(PGraphics g) {
    float strength = 1 - .22f * rainAmount;
    g.ambientLight(135 * strength, 141 * strength, 129 * strength);
    g.directionalLight(205 * strength, 203 * strength, 177 * strength, -.4f, .8f, -.25f);
  }

  void overlay(float top, int viewWidth, int viewHeight) {
    if (rainAmount <= .001f) return;
    // Main-window 2D overlay; never change the offscreen 3D projection/camera.
    pushStyle(); clip(0, top, viewWidth, viewHeight);
    noStroke(); fill(36, 49, 68, rainAmount * 19); rect(0, top, viewWidth, viewHeight);
    stroke(185, 213, 232, rainAmount * 150); strokeWeight(1.1f);
    for (int i = 0; i < 145; i++) {
      float x = ((i * 137.7f + time * 38) % (viewWidth + 50)) - 25;
      float y = top + ((i * 83.9f + time * (320 + i % 5 * 25)) % (viewHeight + 60)) - 30;
      line(x, y, x - 5, y + 16);
    }
    noClip(); popStyle();
  }
}
