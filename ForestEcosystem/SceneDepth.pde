// 발밑 Y좌표 순서대로 장식과 동물을 함께 그린다.
class SceneDepth implements Comparable<SceneDepth> {
  final float depth;
  final boolean animal;
  final int index;
  SceneDepth(float depth, boolean animal, int index) {
    this.depth = depth;
    this.animal = animal;
    this.index = index;
  }
  public int compareTo(SceneDepth other) {
    int order = Float.compare(depth, other.depth);
    if (order != 0) return order;
    if (animal == other.animal) return Integer.compare(index, other.index);
    return animal ? -1 : 1;
  }
}
