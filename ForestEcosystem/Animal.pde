// 담당 A. 개체 상태와 탐색, 추격, 도망, 섭식, 휴식 판단을 담당한다.
// 구현 기준은 ../문서/개발가이드.md를 따른다.
class Animal {
  private static final int WANDER_TURN_STEPS = 12;
  private static final int SATED_CYCLE_STEPS = 40;
  private static final float MAX_WANDER_TURN = 25.0f * DEG_TO_RAD;
  private static final float SATED_ENERGY = 85;
  private static final float SATED_SPEED_FACTOR = 0.6f;
  final long id;
  final Species species;
  final Sex sex;
  final SpeciesProfile profile;
  final double initialAgeSeconds, lifespanSeconds, bornAtSeconds;
  long nextAttackStep, nextBirthStep, lastPreySeenStep, lastFedStep = -1, lastAttackStep = -1;
  boolean exhausted, healing, seekingGrass;
  long nextHuntStep;
  DeathCause deathCause;
  Animal prey;
  float lastSeenX, lastSeenY, fleeDirection;
  long fleeUntilStep;
  float x, y, directionRadians;
  float health, energy = 70, stamina = EcosystemConfig.MAX_STAMINA;
  AnimalState state = AnimalState.WANDER;
  int forageSteps;
  private int wanderSteps;
  private int satedSteps;
  boolean inCave;
  float caveInsideX, caveInsideY, caveRestX, caveRestY;
  private boolean returningToCave;
  private PVector habitatGoal;

  Animal(long id, Species species, Sex sex, SpeciesProfile profile) {
    this(id, species, sex, profile, 0, false);
  }

  Animal(long id, Species species, Sex sex, SpeciesProfile profile, double bornAtSeconds, boolean newborn) {
    this.id = id;
    this.bornAtSeconds = bornAtSeconds;
    this.species = species;
    this.sex = sex;
    this.profile = profile;
    PVector position = forestTerrain.landPosition(species);
    x = position.x;
    y = position.y;
    habitatGoal = position.copy();
    directionRadians = random(TWO_PI);
    health = profile.maxHealth;
    lifespanSeconds = random((float) profile.minLifespanSeconds, (float) profile.maxLifespanSeconds);
    initialAgeSeconds = newborn ? 0 : random((float) profile.maturitySeconds, (float) (lifespanSeconds / 2));
    if (newborn) energy = 60;
  }

  boolean eatsGrassAsPrimaryFood() {
    return species != Species.LEOPARD_CAT && species != Species.MARTEN;
  }

  void spendEnergy() {
    float rate = eatsGrassAsPrimaryFood() ? 0.8f : 1.0f;
    energy = max(0, energy - (float) ((state == AnimalState.REST ? 0.15f : rate) * EcosystemConfig.STEP_SECONDS));
  }

  boolean eatGrassIfInReach(Plant plant) {
    if (plant == null || !plant.active || energy >= SATED_ENERGY) return false;
    float dx = plant.x - x;
    float dy = plant.y - y;
    if (dx * dx + dy * dy > 1.5f * 1.5f) return false;
    feed(eatsGrassAsPrimaryFood() ? 22 : 8);
    return true;
  }

  void feed(float amount) {
    energy = min(EcosystemConfig.MAX_ENERGY, energy + amount);
    state = AnimalState.EAT;
  }

  double age(double elapsedSeconds) {
    return initialAgeSeconds + elapsedSeconds - bornAtSeconds;
  }

  boolean hungry() {
    return energy < SATED_ENERGY;
  }

  boolean canSee(float targetX, float targetY, float range) {
    float dx = targetX - x;
    float dy = targetY - y;
    float distanceSquared = dx * dx + dy * dy;
    return distanceSquared <= range * range
      && dx * cos(directionRadians) + dy * sin(directionRadians)
        >= sqrt(distanceSquared) * cos(profile.visionAngleRadians / 2);
  }

  void sprint() {
    float rate = species == Species.LEOPARD_CAT ? 22 : species == Species.MARTEN ? 16 : 18;
    stamina = max(0, stamina - (float) (rate * EcosystemConfig.STEP_SECONDS));
    if (stamina <= 10) exhausted = true;
  }

  boolean restIfNeeded() {
    if (stamina <= 10) exhausted = true;
    if (energy < 55 || health >= profile.maxHealth * 0.9f) healing = false;
    else if (health <= profile.maxHealth * 0.8f) healing = true;
    if (!exhausted && !healing) return false;
    rest();
    return true;
  }

  void rest() {
    state = AnimalState.REST;
    stamina = min(EcosystemConfig.MAX_STAMINA, stamina + (float) (20 * EcosystemConfig.STEP_SECONDS));
    if (stamina >= 60) exhausted = false;
    if (energy >= 55 && health < profile.maxHealth * 0.9f) {
      health = min(profile.maxHealth * 0.9f, health + (float) (2 * EcosystemConfig.STEP_SECONDS));
    }
  }

  void moveToward(float targetX, float targetY, float speed) {
    float dx = targetX - x;
    float dy = targetY - y;
    if (dx == 0 && dy == 0) return;
    directionRadians = atan2(dy, dx);
    moveForward(min(sqrt(dx * dx + dy * dy), (float) (speed * EcosystemConfig.STEP_SECONDS)));
  }

  void flee(float speed) {
    state = AnimalState.FLEE;
    directionRadians = fleeDirection;
    moveForward((float) (speed * EcosystemConfig.STEP_SECONDS));
    fleeDirection = directionRadians;
  }

  Plant nearestVisiblePlant(List<Plant> candidates, float range) {
    Plant nearest = null;
    float nearestDistanceSquared = Float.POSITIVE_INFINITY;
    float forwardX = cos(directionRadians);
    float forwardY = sin(directionRadians);
    float minimumCosine = cos(profile.visionAngleRadians / 2);
    float rangeSquared = range * range;
    for (Plant plant : candidates) {
      float dx = plant.x - x;
      float dy = plant.y - y;
      float distanceSquared = dx * dx + dy * dy;
      if (!plant.active || distanceSquared > rangeSquared || distanceSquared >= nearestDistanceSquared) continue;
      if (dx * forwardX + dy * forwardY < sqrt(distanceSquared) * minimumCosine) continue;
      if (!forestTerrain.clearPath(x, y, plant.x, plant.y)) continue;
      nearest = plant;
      nearestDistanceSquared = distanceSquared;
    }
    return nearest;
  }

  void move(Plant target) {
    if (target != null && energy < SATED_ENERGY) {
      state = AnimalState.SEEK_FOOD;
      wanderSteps = 0;
      satedSteps = 0;
      moveToward(target.x, target.y, profile.baseSpeed);
      return;
    }

    state = AnimalState.WANDER;
    float speed = profile.baseSpeed;
    if (energy >= SATED_ENERGY) {
      boolean moving = satedSteps < SATED_CYCLE_STEPS / 2;
      satedSteps = (satedSteps + 1) % SATED_CYCLE_STEPS;
      if (!moving) {
        rest();
        return;
      }
      speed *= SATED_SPEED_FACTOR;
    } else {
      satedSteps = 0;
    }
    if (++wanderSteps == WANDER_TURN_STEPS) {
      directionRadians += random(-MAX_WANDER_TURN, MAX_WANDER_TURN);
      if (forestTerrain.habitatAt(x, y) != forestTerrain.preferredHabitat(species)) {
        if (dist(x, y, habitatGoal.x, habitatGoal.y) < 3) habitatGoal = forestTerrain.landPosition(species);
        PVector waypoint = forestTerrain.nextWaypoint(x, y, habitatGoal.x, habitatGoal.y);
        if (waypoint != null) directionRadians = atan2(waypoint.y - y, waypoint.x - x);
      }
      wanderSteps = 0;
    }
    moveForward((float) (speed * EcosystemConfig.STEP_SECONDS));
  }

  private void moveForward(float distance) {
    float oldX = x, oldY = y;
    float dx = cos(directionRadians) * distance;
    float dy = sin(directionRadians) * distance;
    x += dx;
    y += dy;
    if ((x <= 0 && dx < 0) || (x >= EcosystemConfig.MAP_WIDTH && dx > 0)) {
      x = constrain(x, 0, EcosystemConfig.MAP_WIDTH);
      directionRadians = PI - directionRadians;
    }
    if ((y <= 0 && dy < 0) || (y >= EcosystemConfig.MAP_HEIGHT && dy > 0)) {
      y = constrain(y, 0, EcosystemConfig.MAP_HEIGHT);
      directionRadians = -directionRadians;
    }
    if (!forestTerrain.clearPath(oldX, oldY, x, y)) {
      x = oldX;
      y = oldY;
      directionRadians += random(1) < 0.5f ? HALF_PI : -HALF_PI;
    }
    directionRadians = (directionRadians % TWO_PI + TWO_PI) % TWO_PI;
  }

  // 기존 포만 85·휴식 종료 55 기준을 은신처 이용에도 적용한다.
  boolean updateShelter() {
    if (species != Species.VOLE) return false;
    if (energy < 55) {
      inCave = false;
      returningToCave = false;
      return false;
    }
    if (inCave) {
      float dx = caveRestX - caveInsideX, dy = caveRestY - caveInsideY;
      float remaining = sqrt(dx * dx + dy * dy);
      if (remaining <= 0.05f) {
        caveInsideX = caveRestX;
        caveInsideY = caveRestY;
        state = AnimalState.REST;
        rest();
      } else {
        state = AnimalState.WANDER;
        directionRadians = atan2(dy, dx);
        float distance = min(remaining, profile.baseSpeed * (hungry() ? 1 : SATED_SPEED_FACTOR) * (float)EcosystemConfig.STEP_SECONDS);
        caveInsideX += dx / remaining * distance;
        caveInsideY += dy / remaining * distance;
      }
      return true;
    }
    if (energy >= SATED_ENERGY) returningToCave = true;
    if (!returningToCave) return false;
    float distance = dist(x, y, forestTerrain.caveX, forestTerrain.caveY);
    if (distance <= 1) {
      x = forestTerrain.caveX;
      y = forestTerrain.caveY;
      inCave = true;
      caveInsideX = 50;
      caveInsideY = 58;
      caveRestX = random(10, 90);
      caveRestY = random(10, 46);
      state = AnimalState.WANDER;
      return true;
    }
    PVector waypoint = forestTerrain.nextWaypoint(x, y, forestTerrain.caveX, forestTerrain.caveY);
    if (waypoint == null) {
      returningToCave = false;
      return false;
    }
    state = AnimalState.WANDER;
    directionRadians = atan2(waypoint.y - y, waypoint.x - x);
    moveForward(min(dist(x, y, waypoint.x, waypoint.y), profile.baseSpeed * (hungry() ? 1 : SATED_SPEED_FACTOR) * (float)EcosystemConfig.STEP_SECONDS));
    return true;
  }

  float visionRange(boolean night) {
    return species == Species.LEOPARD_CAT ? profile.visionRange * (night ? 1.35f : 0.65f) : profile.visionRange;
  }

  AnimalSnapshot snapshot(double elapsedSeconds, float effectiveVisionRange) {
    return new AnimalSnapshot(id, species, sex, state, x, y, directionRadians,
      health, profile.maxHealth, energy, EcosystemConfig.MAX_ENERGY, stamina, EcosystemConfig.MAX_STAMINA,
      age(elapsedSeconds), lifespanSeconds, profile.baseSpeed,
      profile.sprintSpeed, effectiveVisionRange, profile.visionAngleRadians, lastAttackStep, lastFedStep);
  }
}
