class PopulationHistory {
  PopulationInitialState initial;
  final List<PopulationEvent> events = new ArrayList<PopulationEvent>();

  void update(PopulationInitialState newInitial, List<PopulationEvent> changes) {
    if (initial != newInitial) {
      initial = newInitial;
      events.clear();
    }
    events.addAll(changes);
  }
}
