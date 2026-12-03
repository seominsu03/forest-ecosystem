class Plant {
  private static final int REGROWTH_TICKS = (int) (30 / EcosystemConfig.STEP_SECONDS) * 2;
  final long id;
  float x, y;
  boolean active = true;
  private int remainingTicks;

  Plant(long id) {
    this.id = id;
    x = random(EcosystemConfig.MAP_WIDTH);
    y = random(EcosystemConfig.MAP_HEIGHT);
  }

  void consume() {
    active = false;
    remainingTicks = REGROWTH_TICKS;
  }

  boolean regrow(DisasterSnapshot disaster) {
    remainingTicks -= disaster.type == DisasterType.DROUGHT ? 1 : 2;
    if (remainingTicks > 0) return false;
    replant(disaster);
    return true;
  }

  void replant(DisasterSnapshot disaster) {
    do {
      x = random(EcosystemConfig.MAP_WIDTH);
      y = random(EcosystemConfig.MAP_HEIGHT);
    } while (disaster.type == DisasterType.WILDFIRE
      && sq(x - disaster.centerX) + sq(y - disaster.centerY) <= sq(disaster.radius));
    active = true;
  }

  PlantSnapshot snapshot() {
    return new PlantSnapshot(id, x, y, active);
  }
}
