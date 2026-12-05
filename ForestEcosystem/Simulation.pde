// 담당 A. 고정 시간 단계, 상호작용, 상태 갱신과 초기화를 담당한다.
// 구현 기준은 ../문서/개발가이드.md를 따른다.
class Simulation {
  private static final double STEP_ROUNDING_TOLERANCE = 1e-12d;
  private static final long DIGESTION_STEPS = (long) (45 / EcosystemConfig.STEP_SECONDS);
  private static final float HUNT_ENERGY = 50;
  private static final float FULL_PREY_DETECTION_COUNT = 20;
  private static final long WEATHER_STEPS = (long) (15 / EcosystemConfig.STEP_SECONDS);
  private static final long LIGHTNING_DISPLAY_STEPS = (long) (0.6 / EcosystemConfig.STEP_SECONDS + 0.5);
  private static final float LIGHTNING_RADIUS = 2;
  private WeatherType weather = WeatherType.CLEAR;
  private long weatherEndStep;
  private LightningStrike lightning;
  private final EcosystemConfig config = new EcosystemConfig();
  private final List<Animal> animals = new ArrayList<Animal>();
  private final SpatialGrid<Animal> animalGrid = new SpatialGrid<Animal>();
  private final List<Animal> nearbyAnimals = new ArrayList<Animal>();
  private final List<PopulationEvent> events = new ArrayList<PopulationEvent>();
  private final DisasterController disasters = new DisasterController();
  private DisasterSnapshot disaster = disasters.current();
  private long nextAnimalId, nextEventId;
  private int activePlants;
  private final List<Plant> plants = new ArrayList<Plant>();
  private final SpatialGrid<Plant> plantGrid = new SpatialGrid<Plant>();
  private final List<Plant> nearbyPlants = new ArrayList<Plant>();
  private final Map<Species, Integer> counts = new EnumMap<Species, Integer>(Species.class);
  private long lastRunId, runId, step;
  private double pendingSeconds;
  private double speedMultiplier = 1.0;
  private SimulationState state = SimulationState.READY;
  private PopulationInitialState initialPopulation;
  private SimulationSnapshot latestSnapshot = captureSnapshot();
  private StartSettings startSettings;

  StartSettings defaultStartSettings() {
    return config.defaultStartSettings();
  }

  boolean applyRequest(SimulationRequest request) {
    switch (request.type) {
      case START:
        if (state != SimulationState.READY || !config.validStartSettings(request.startSettings)) return false;
        start(request.startSettings);
        break;
      case PAUSE:
        if (state != SimulationState.RUNNING) return false;
        state = SimulationState.PAUSED;
        break;
      case RESUME:
        if (state != SimulationState.PAUSED) return false;
        state = SimulationState.RUNNING;
        break;
      case RESET:
        reset();
        break;
      case SET_SPEED:
        double speed = request.speedMultiplier;
        if (speed != 0.5 && speed != 1.0 && speed != 3.0) return false;
        speedMultiplier = speed;
        break;
      case SET_WEATHER:
        if (state == SimulationState.FINISHED) return false;
        if (weather != request.weather) {
          weather = request.weather;
          weatherEndStep = step + WEATHER_STEPS;
        }
        break;
      case STRIKE_LIGHTNING:
        if (state != SimulationState.RUNNING) return false;
        strikeLightning();
        break;
    }
    latestSnapshot = captureSnapshot();
    return true;
  }

  void advance(double realElapsedSeconds) {
    if (!Double.isFinite(realElapsedSeconds) || realElapsedSeconds < 0) {
      throw new IllegalArgumentException("Elapsed time must be finite and nonnegative.");
    }
    if (state != SimulationState.RUNNING) return;

    double accumulatedSeconds = pendingSeconds + realElapsedSeconds * speedMultiplier;
    double elapsedSteps = Math.floor((accumulatedSeconds + STEP_ROUNDING_TOLERANCE) / EcosystemConfig.STEP_SECONDS);
    if (elapsedSteps >= Long.MAX_VALUE - step) {
      throw new IllegalArgumentException("Elapsed time exceeds the simulation step range.");
    }
    long completedSteps = (long) elapsedSteps;
    pendingSeconds = Math.max(0, accumulatedSeconds - completedSteps * EcosystemConfig.STEP_SECONDS);
    if (completedSteps == 0) return;
    for (long index = 0; index < completedSteps && state == SimulationState.RUNNING; index++) {
      advanceStep();
    }
    latestSnapshot = captureSnapshot();
  }

  SimulationSnapshot snapshot() {
    return latestSnapshot;
  }

  // Null while READY. The record stays at step 0 throughout its run.
  PopulationInitialState initialPopulation() {
    return initialPopulation;
  }

  private void start(StartSettings settings) {
    startSettings = settings;
    runId = ++lastRunId;
    for (Species species : Species.values()) {
      int count = config.initialCount(species, settings);
      counts.put(species, count);
      for (int index = 0; index < count; index++) {
        Sex sex = index < count / 2 ? Sex.FEMALE : Sex.MALE;
        Animal animal = new Animal(++nextAnimalId, species, sex, config.profiles.get(species));
        animals.add(animal);
        animalGrid.add(animal, animal.x, animal.y);
      }
    }
    for (int index = 0; index < EcosystemConfig.INITIAL_PLANTS; index++) {
      Plant plant = new Plant(index + 1L);
      plants.add(plant);
      activePlants++;
      plantGrid.add(plant, plant.x, plant.y);
    }
    initialPopulation = new PopulationInitialState(runId, counts);
    state = SimulationState.RUNNING;
  }

  private void reset() {
    animals.clear();
    animalGrid.clear();
    nearbyAnimals.clear();
    events.clear();
    nextAnimalId = nextEventId = 0;
    activePlants = 0;
    weather = WeatherType.CLEAR;
    weatherEndStep = 0;
    lightning = null;
    disasters.reset();
    disaster = disasters.current();
    plants.clear();
    plantGrid.clear();
    nearbyPlants.clear();
    counts.clear();
    initialPopulation = null;
    startSettings = null;
    runId = 0;
    step = 0;
    pendingSeconds = 0;
    speedMultiplier = 1.0;
    state = SimulationState.READY;
  }

  List<PopulationEvent> populationEventsAfter(long eventId) {
    if (eventId >= events.size()) return Collections.emptyList();
    int start = (int) Math.max(0L, eventId);
    return new ArrayList<PopulationEvent>(events.subList(start, events.size()));
  }

  List<Long> caveAnimalIds() {
    List<Long> result = new ArrayList<Long>();
    for (Animal animal : animals) if (animal.inCave) result.add(animal.id);
    return Collections.unmodifiableList(result);
  }

  List<CavePlacement> cavePlacements() {
    List<CavePlacement> result = new ArrayList<CavePlacement>();
    for (Animal animal : animals) {
      if (animal.inCave) result.add(new CavePlacement(animal.id, animal.caveInsideX, animal.caveInsideY));
    }
    return Collections.unmodifiableList(result);
  }

  private void advanceStep() {
    step++;
    if (step >= weatherEndStep) weather = WeatherType.CLEAR;
    if (lightning != null && step - lightning.step >= LIGHTNING_DISPLAY_STEPS) lightning = null;
    disaster = disasters.update(step);
    updatePlants();
    double now = step * EcosystemConfig.STEP_SECONDS;
    for (Animal animal : animals) {
      animal.spendEnergy();
      if (animal.energy <= 0) damage(animal, (float) (3 * EcosystemConfig.STEP_SECONDS), DeathCause.STARVATION);
      if (!animal.inCave && inFire(animal.x, animal.y)) {
        damage(animal, (float) (8 * EcosystemConfig.STEP_SECONDS), DeathCause.WILDFIRE);
      }
      if (animal.age(now) >= animal.lifespanSeconds) damage(animal, animal.health, DeathCause.OLD_AGE);
      if (animal.health <= 0) continue;
      float oldX = animal.x;
      float oldY = animal.y;
      moveAndFeed(animal);
      animalGrid.move(animal, oldX, oldY, animal.x, animal.y);
    }
    for (Animal hunter : animals) {
      if (hunter.health > 0 && hunter.state == AnimalState.CHASE) attack(hunter);
    }
    removeDead();
    breed(now);
    finishIfEmpty();
  }

  private void strikeLightning() {
    lightning = new LightningStrike(step, random(EcosystemConfig.MAP_WIDTH),
      random(EcosystemConfig.MAP_HEIGHT), LIGHTNING_RADIUS);
    for (Animal animal : animals) {
      if (!animal.inCave && squaredDistance(animal.x, animal.y, lightning.x, lightning.y) <= sq(lightning.radius)) {
        damage(animal, animal.health, DeathCause.LIGHTNING);
      }
    }
    removeDead();
    finishIfEmpty();
  }

  private void damage(Animal animal, float amount, DeathCause cause) {
    if (animal.health <= 0) return;
    animal.health = max(0, animal.health - amount);
    if (animal.health == 0) animal.deathCause = cause;
  }

  private void removeDead() {
    animals.removeIf(animal -> {
      if (animal.health > 0) return false;
      animalGrid.remove(animal, animal.x, animal.y);
      record(animal.species, PopulationEventType.DEATH, animal.deathCause);
      return true;
    });
  }

  private void finishIfEmpty() {
    if (animals.isEmpty()) {
      pendingSeconds = 0;
      state = SimulationState.FINISHED;
    }
  }

  private void updatePlants() {
    for (Plant plant : plants) {
      if (plant.active && inFire(plant.x, plant.y)) consume(plant);
      if (!plant.active && plant.regrow(disaster, weather)) {
        plantGrid.add(plant, plant.x, plant.y);
        activePlants++;
      }
    }
  }

  private boolean inFire(float x, float y) {
    return disaster.type == DisasterType.WILDFIRE
      && squaredDistance(x, y, disaster.centerX, disaster.centerY) <= sq(disaster.radius);
  }

  private void consume(Plant plant) {
    plant.consume();
    plantGrid.remove(plant, plant.x, plant.y);
    activePlants--;
  }

  private void moveAndFeed(Animal animal) {
    boolean herbivore = animal.eatsGrassAsPrimaryFood();
    float range = effectiveVisionRange(animal);
    Animal visible = animal.inCave ? null : nearestAnimal(animal, herbivore, range);
    if (herbivore && flee(animal, visible)) {
      animal.forageSteps = 0;
      return;
    }
    if (animal.updateShelter()) {
      animal.forageSteps = 0;
      return;
    }
    if (!herbivore && visible != null) animal.lastPreySeenStep = step;
    if (animal.restIfNeeded()) {
      animal.prey = null;
      animal.forageSteps = 0;
      return;
    }
    if (!herbivore && chase(animal, visible)) {
      animal.forageSteps = 0;
      return;
    }
    if (!animal.hungry()) animal.seekingGrass = false;
    if (!herbivore && visible == null && animal.energy <= 30 && step - animal.lastPreySeenStep >= 120) {
      animal.seekingGrass = true;
    }

    Plant target = null;
    if (animal.hungry() && (herbivore || animal.seekingGrass)) {
      plantGrid.collectNearby(animal.x, animal.y, range, nearbyPlants);
      target = animal.nearestVisiblePlant(nearbyPlants, range);
    }
    animal.move(target);
    if (animal.eatGrassIfInReach(target)) {
      consume(target);
      animal.lastFedStep = step;
      animal.forageSteps = 0;
    } else if (target == null && animal.energy <= 35 && (herbivore || animal.seekingGrass)
        && !inFire(animal.x, animal.y)) {
      // Ground cover is an unlimited food source even when visible patches are depleted.
      int forageSteps = disaster.type == DisasterType.DROUGHT ? 240 : 120;
      animal.forageSteps++;
      if (animal.forageSteps >= forageSteps) {
        animal.feed(herbivore ? 22 : 8);
        animal.lastFedStep = step;
        animal.forageSteps = 0;
      }
    } else {
      animal.forageSteps = 0;
    }
  }

  private Animal nearestAnimal(Animal animal, boolean threat, float range) {
    animalGrid.collectNearby(animal.x, animal.y, range, nearbyAnimals);
    Animal nearest = null;
    float best = Float.POSITIVE_INFINITY;
    for (Animal other : nearbyAnimals) {
      if (other.health <= 0 || other.inCave) continue;
      boolean matches = threat ? config.hunts(other.species, animal.species)
        : config.hunts(animal.species, other.species);
      float distance = squaredDistance(animal.x, animal.y, other.x, other.y);
      if (!matches || distance >= best) continue;
      // Sparse prey are harder to find, but can still be hunted at close range.
      float detectionRange = threat ? range
        : range * constrain(counts.get(other.species) / FULL_PREY_DETECTION_COUNT, 0.15f, 1);
      if (!animal.canSee(other.x, other.y, detectionRange)
          || !forestTerrain.clearPath(animal.x, animal.y, other.x, other.y)) continue;
      nearest = other;
      best = distance;
    }
    return nearest;
  }

  private boolean flee(Animal animal, Animal threat) {
    if (threat != null) {
      animal.fleeDirection = atan2(animal.y - threat.y, animal.x - threat.x);
      animal.fleeUntilStep = step + 20;
    }
    if (threat == null && (step >= animal.fleeUntilStep || animal.exhausted)) return false;
    if (!animal.exhausted) animal.sprint();
    animal.flee(animal.exhausted ? animal.profile.baseSpeed : animal.profile.sprintSpeed);
    return true;
  }

  private boolean chase(Animal hunter, Animal visible) {
    if (hunter.energy > HUNT_ENERGY || step < hunter.nextHuntStep) {
      hunter.prey = null;
      return false;
    }
    if (visible != null) {
      hunter.prey = visible;
      hunter.lastSeenX = visible.x;
      hunter.lastSeenY = visible.y;
      hunter.seekingGrass = false;
    }
    if (hunter.prey == null || hunter.prey.health <= 0 || hunter.prey.inCave
        || (visible == null && squaredDistance(hunter.x, hunter.y, hunter.lastSeenX, hunter.lastSeenY) < 0.01f)) {
      hunter.prey = null;
      return false;
    }
    hunter.sprint();
    if (hunter.exhausted) {
      hunter.prey = null;
      hunter.rest();
      return true;
    }
    hunter.state = AnimalState.CHASE;
    hunter.moveToward(hunter.lastSeenX, hunter.lastSeenY, hunter.profile.sprintSpeed);
    return true;
  }

  private void attack(Animal hunter) {
    Animal prey = hunter.prey;
    if (prey == null || prey.inCave || prey.health <= 0 || step < hunter.nextAttackStep
        || squaredDistance(hunter.x, hunter.y, prey.x, prey.y) > sq(2.5f)
        || !forestTerrain.clearPath(hunter.x, hunter.y, prey.x, prey.y)) return;
    hunter.nextAttackStep = step + 16;
    hunter.state = AnimalState.ATTACK;
    hunter.lastAttackStep = step;
    damage(prey, hunter.profile.attackDamage, DeathCause.PREDATION);
    if (prey.health <= 0) {
      hunter.feed(config.preyEnergy(prey.species));
      hunter.lastFedStep = step;
      hunter.nextHuntStep = step + DIGESTION_STEPS;
      hunter.prey = null;
    }
  }

  private void breed(double now) {
    int parentCount = animals.size();
    for (int index = 0; index < parentCount; index++) {
      Animal mother = animals.get(index);
      if (mother.sex != Sex.FEMALE || !canBreed(mother, now)) continue;
      animalGrid.collectNearby(mother.x, mother.y, 3, nearbyAnimals);
      for (Animal father : nearbyAnimals) {
        if (father.species != mother.species || father.sex != Sex.MALE || !canBreed(father, now)
            || !canMeet(mother, father)) continue;
        long interval = Math.round(mother.profile.reproductionIntervalSeconds
          * startSettings.reproductionIntervalMultiplier / EcosystemConfig.STEP_SECONDS);
        mother.nextBirthStep = father.nextBirthStep = step + interval;
        mother.energy = max(0, mother.energy - 20);
        father.energy = max(0, father.energy - 20);
        Sex sex = random(1) < 0.5f ? Sex.FEMALE : Sex.MALE;
        Animal child = new Animal(++nextAnimalId, mother.species, sex, mother.profile, now, true);
        child.x = (mother.x + father.x) / 2;
        child.y = (mother.y + father.y) / 2;
        if (mother.inCave) {
          child.inCave = true;
          child.caveInsideX = child.caveRestX = (mother.caveInsideX + father.caveInsideX) / 2;
          child.caveInsideY = child.caveRestY = (mother.caveInsideY + father.caveInsideY) / 2;
        }
        animals.add(child);
        animalGrid.add(child, child.x, child.y);
        record(child.species, PopulationEventType.BIRTH, null);
        break;
      }
    }
  }

  private boolean canMeet(Animal mother, Animal father) {
    if (mother.inCave != father.inCave) return false;
    if (mother.inCave) {
      return squaredDistance(mother.caveInsideX, mother.caveInsideY, father.caveInsideX, father.caveInsideY) <= 9;
    }
    return squaredDistance(mother.x, mother.y, father.x, father.y) <= 9
      && forestTerrain.clearPath(mother.x, mother.y, father.x, father.y);
  }

  private boolean canBreed(Animal animal, double now) {
    return step >= animal.nextBirthStep && animal.age(now) >= animal.profile.maturitySeconds;
  }

  private void record(Species species, PopulationEventType type, DeathCause cause) {
    PopulationEvent event = new PopulationEvent(runId, ++nextEventId, step, species, type, cause);
    counts.put(species, counts.get(species) + event.delta());
    events.add(event);
  }

  private float squaredDistance(float x1, float y1, float x2, float y2) {
    return sq(x1 - x2) + sq(y1 - y2);
  }

  private float effectiveVisionRange(Animal animal) {
    float range = animal.visionRange(config.isNight(step));
    return weather == WeatherType.CLOUDY ? range * 0.9f : range;
  }

  private SimulationSnapshot captureSnapshot() {
    List<AnimalSnapshot> animalSnapshots = new ArrayList<AnimalSnapshot>(animals.size());
    List<PlantSnapshot> plantSnapshots = new ArrayList<PlantSnapshot>(plants.size());
    for (Animal animal : animals) {
      animalSnapshots.add(animal.snapshot(step * EcosystemConfig.STEP_SECONDS, effectiveVisionRange(animal)));
    }
    for (Plant plant : plants) {
      plantSnapshots.add(plant.snapshot());
    }
    return new SimulationSnapshot(runId, step, state, speedMultiplier, EcosystemConfig.MAP_WIDTH,
      EcosystemConfig.MAP_HEIGHT, animalSnapshots, plantSnapshots, counts, activePlants, disaster, weather, lightning);
  }
}
