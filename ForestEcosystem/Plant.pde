class Plant {
  private static final int REGROWTH_TICKS = (int) (EcosystemConfig.PLANT_REGROWTH_SECONDS / EcosystemConfig.STEP_SECONDS) * 8;
  final long id;
  float x, y;
  boolean active = true;
  private int remainingTicks;

  Plant(long id) {
    this.id = id;
    randomizeLocation();
  }

  void consume() {
    active = false;
    remainingTicks = REGROWTH_TICKS;
  }

  boolean regrow(DisasterSnapshot disaster, WeatherType weather) {
    int normalRate = 8; // Rain has no additional growth multiplier in the agreed rules.
    remainingTicks -= disaster.type == DisasterType.DROUGHT ? normalRate / 2 : normalRate;
    if (remainingTicks > 0) return false;
    replant(disaster);
    return true;
  }

  void replant(DisasterSnapshot disaster) {
    do {
      randomizeLocation();
    } while (disaster.type == DisasterType.WILDFIRE
      && sq(x - disaster.centerX) + sq(y - disaster.centerY) <= sq(disaster.radius));
    active = true;
  }

  private void randomizeLocation() {
    PVector position = forestTerrain.landPosition(null);
    x = position.x;
    y = position.y;
  }

  PlantSnapshot snapshot() {
    return new PlantSnapshot(id, x, y, active);
  }
}
