class DisasterController {
  private final DisasterSnapshot none = new DisasterSnapshot(DisasterType.NONE, 0, 0, 0, 0, 0);
  private DisasterSnapshot disaster = none;

  DisasterSnapshot current() {
    return disaster;
  }

  void reset() {
    disaster = none;
  }

  DisasterSnapshot cancelDryDisaster() {
    if(disaster.type==DisasterType.DROUGHT || disaster.type==DisasterType.WILDFIRE)disaster=none;
    return disaster;
  }

  DisasterSnapshot update(long step,boolean raining) {
    if(raining)cancelDryDisaster();
    if (step >= disaster.endStep) disaster = none;
    if (disaster != none || step % EcosystemConfig.DAY_STEPS != EcosystemConfig.DAY_STEPS / 4) return disaster;
    if(raining)return disaster; // Neither drought nor wildfire starts during rain.
    float roll = random(1);
    if (roll < 0.10f) {
      long duration = (1 + (int) random(3)) * EcosystemConfig.DAY_STEPS;
      disaster = new DisasterSnapshot(DisasterType.DROUGHT, step, step + duration, 0, 0, 0);
    } else if (roll < 0.15f) {
      float radius = 22;
      long duration = (long) (random(6, 12) / EcosystemConfig.STEP_SECONDS);
      PVector center=forestTerrain.landPosition(null);
      disaster = new DisasterSnapshot(DisasterType.WILDFIRE, step, step + duration,
        center.x,center.y,radius);
    }
    return disaster;
  }
}
