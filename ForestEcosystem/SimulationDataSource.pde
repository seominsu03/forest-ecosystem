// A의 계산과 B의 표시를 연결한다. 생태 규칙이나 공통 자료형은 바꾸지 않는다.
// 출생·사망은 같은 실행의 사건 커서를 사용해 그래프에 전달한다.
class SimulationDataSource implements SimulationNoticeDataSource, CaveDataSource, PopulationDataSource {
  final Simulation simulation = new Simulation();
  long previousNanos = System.nanoTime();

  void advanceToNow() {
    long now = System.nanoTime();
    double elapsed = (now - previousNanos) / 1000000000.0;
    previousNanos = now;
    simulation.advance(elapsed);
  }

  public List<Long> caveAnimalIds() {
    return simulation.caveAnimalIds();
  }

  public List<CavePlacement> cavePlacements() {
    return simulation.cavePlacements();
  }

  public PopulationInitialState initialPopulation() {
    return simulation.initialPopulation();
  }

  public List<PopulationEvent> populationEventsAfter(long eventId) {
    return simulation.populationEventsAfter(eventId);
  }

  public SimulationSnapshot snapshot() {
    return simulation.snapshot();
  }

  public void submit(SimulationRequest request) {
    // 요청 직전까지의 시간은 이전 진행 상태·배속으로 처리한다.
    // 대기·정지 시간은 A가 무시하며 재개 때 한꺼번에 진행되지 않는다.
    advanceToNow();
    simulation.applyRequest(Objects.requireNonNull(request, "request"));
  }
  public long noticeGeneration() { return simulation.noticeGeneration(); }
  public List<SimulationNotice> simulationNoticesAfter(long id) {
    return simulation.simulationNoticesAfter(id);
  }
}
