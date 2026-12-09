// 담당 A. 고정 시간 단계, 상호작용, 상태 갱신과 초기화를 담당한다.
// 구현 기준은 ../문서/개발가이드.md를 따른다.
class Simulation {
  private static final double STEP_ROUNDING_TOLERANCE = 1e-12d;
  private static final long DIGESTION_STEPS = (long) (45 / EcosystemConfig.STEP_SECONDS);
  private static final float HUNT_ENERGY = 50;
  private static final long LIGHTNING_DISPLAY_STEPS = (long) (0.6 / EcosystemConfig.STEP_SECONDS + 0.5);
  private static final float LIGHTNING_RADIUS = 4;
  private WeatherType weather = WeatherType.CLEAR;
  private long nextWeatherDecisionStep = EcosystemConfig.DAY_STEPS;
  private long nextStrikeId, nextNoticeId, noticeGeneration;
  private final List<SimulationNotice> notices = new ArrayList<SimulationNotice>();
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
        if (speed != 0.5 && speed != 1.0 && speed != 3.0 && speed != 10.0) return false;
        speedMultiplier = speed;
        break;
      case SET_WEATHER:
        if (request.weather != WeatherType.CLEAR && request.weather != WeatherType.RAIN) return false;
        changeWeather(request.weather);
        // Buttons and deliberate thumb measurements both count as user input.
        // Re-selecting the same weather renews the hold without a duplicate event.
        nextWeatherDecisionStep=step+(long)EcosystemConfig.MANUAL_WEATHER_DAYS*EcosystemConfig.DAY_STEPS;
        break;
      case STRIKE_LIGHTNING:
        if (state != SimulationState.RUNNING || weather != WeatherType.RAIN) return false;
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
    notices.clear(); nextNoticeId = 0; noticeGeneration++;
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
    notices.clear(); nextNoticeId = 0; noticeGeneration++; nextStrikeId = 0;
    lightning = null;
    nextWeatherDecisionStep=(long)EcosystemConfig.MANUAL_WEATHER_DAYS*EcosystemConfig.DAY_STEPS;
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
    if (lightning != null && step - lightning.step >= LIGHTNING_DISPLAY_STEPS) lightning = null;
    if(step>=nextWeatherDecisionStep) {
      if(random(1)<EcosystemConfig.WEATHER_CHANGE_CHANCE)
        changeWeather(weather==WeatherType.RAIN?WeatherType.CLEAR:WeatherType.RAIN);
      nextWeatherDecisionStep=step+EcosystemConfig.DAY_STEPS;
    }
    updateDisaster(disaster,disasters.update(step,weather==WeatherType.RAIN));
    updatePlants();
    double now = step * EcosystemConfig.STEP_SECONDS;
    for (Animal animal : animals) {
      if (!animal.inCave && inFire(animal.x, animal.y)) {
        damage(animal, animal.health, DeathCause.WILDFIRE);
        continue;
      }
      animal.spendEnergy();
      if (animal.energy <= 0) damage(animal, (float) (3 * EcosystemConfig.STEP_SECONDS), DeathCause.STARVATION);
      if (animal.age(now) >= animal.lifespanSeconds) damage(animal, animal.health, DeathCause.OLD_AGE);
      if (animal.health <= 0) continue;
      float oldX = animal.x;
      float oldY = animal.y;
      moveAndFeed(animal);
      animalGrid.move(animal, oldX, oldY, animal.x, animal.y);
      if(!animal.inCave && inFire(animal.x,animal.y))damage(animal,animal.health,DeathCause.WILDFIRE);
    }
    for (Animal hunter : animals) {
      if (hunter.health > 0 && hunter.state == AnimalState.CHASE) attack(hunter);
    }
    removeDead();
    breed(now);
    finishIfEmpty();
  }

  private void changeWeather(WeatherType next) {
    if(weather!=next) {
      weather=next;
      notices.add(new SimulationNotice(runId,++nextNoticeId,step,weather));
    }
    if(weather==WeatherType.RAIN)updateDisaster(disaster,disasters.cancelDryDisaster());
  }
  private void updateDisaster(DisasterSnapshot previous,DisasterSnapshot next) {
    disaster=next;
    if(previous.type==next.type && previous.startStep==next.startStep)return;
    if(previous.type!=DisasterType.NONE)notices.add(new SimulationNotice(runId,++nextNoticeId,step,previous,false));
    if(next.type!=DisasterType.NONE)notices.add(new SimulationNotice(runId,++nextNoticeId,step,next,true));
  }

  long noticeGeneration() { return noticeGeneration; }
  List<SimulationNotice> simulationNoticesAfter(long noticeId) {
    ArrayList<SimulationNotice> result = new ArrayList<SimulationNotice>();
    for (SimulationNotice notice : notices) if (notice.id > noticeId) result.add(notice);
    return result;
  }

  private void strikeLightning() {
    float x = random(EcosystemConfig.MAP_WIDTH), y = random(EcosystemConfig.MAP_HEIGHT);
    EnumMap<Species,Integer> victims = new EnumMap<Species,Integer>(Species.class);
    for (Species species : Species.values()) victims.put(species,0);
    for (Animal animal : animals) {
      if (animal.health > 0 && !animal.inCave && squaredDistance(animal.x,animal.y,x,y) <= sq(LIGHTNING_RADIUS)) {
        victims.put(animal.species,victims.get(animal.species)+1);
        damage(animal,animal.health,DeathCause.LIGHTNING);
      }
    }
    lightning = new LightningStrike(++nextStrikeId,step,x,y,LIGHTNING_RADIUS,victims);
    notices.add(new SimulationNotice(runId,++nextNoticeId,lightning));
    removeDead(); finishIfEmpty();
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
    return disaster.type == DisasterType.WILDFIRE && forestTerrain.isLand(x,y)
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
      return;
    }
    if (animal.updateShelter()) {
      return;
    }
    if (!herbivore && visible != null) animal.lastPreySeenStep = step;
    if (animal.restIfNeeded()) {
      animal.prey = null;
      return;
    }
    if (!herbivore && chase(animal, visible)) {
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
      float detectionRange = range;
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
    if (hunter.stamina <= 10 || hunter.exhausted) { hunter.prey=null; hunter.rest(); return; }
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
    return animal.health > 0 && animal.energy >= 75
      && step >= animal.nextBirthStep && animal.age(now) >= animal.profile.maturitySeconds;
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
    return range;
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
