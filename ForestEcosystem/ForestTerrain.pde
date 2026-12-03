// 배경과 생태 계산이 공유하는 지형. 좌표는 200×150 지도 단위다.
class ForestTerrain {
  final float tileSize = 5;
  final int columns = 40, rows = 30;
  final float cliffBottom = 30;
  final float caveX = 30, caveY = 32;

  boolean isWaterTile(int column, int row) {
    return (column >= 10 && column < 23 && row >= 7 && row < 18)
      || (column >= 22 && column < 40 && row >= 10 && row < 14);
  }

  boolean isLand(float x, float y) {
    return x >= 1 && x < 199 && y >= cliffBottom + 1 && y < 149
      && !isWaterTile(floor(x / tileSize), floor(y / tileSize));
  }

  boolean clearPath(float x, float y, float toX, float toY) {
    int samples = max(1, ceil(dist(x, y, toX, toY) / 0.5f));
    for (int i = 0; i <= samples; i++) {
      float fraction = (float)i / samples;
      if (!isLand(lerp(x, toX, fraction), lerp(y, toY, fraction))) return false;
    }
    return true;
  }

  // 0 초지, 1 관목, 2 숲, 3 물가. 물 자체는 서식지가 아니다.
  int habitatAt(float x, float y) {
    int column = floor(x / tileSize), row = floor(y / tileSize);
    for (int dy = -1; dy <= 1; dy++) {
      for (int dx = -1; dx <= 1; dx++) {
        if (isWaterTile(column + dx, row + dy)) return 3;
      }
    }
    if (x < 65 && y < 35) return 1;
    if (x >= 135) return 2;
    return 0;
  }

  int preferredHabitat(Species species) {
    if (species == Species.VOLE) return 1;
    if (species == Species.ROE_DEER || species == Species.MARTEN) return 2;
    if (species == Species.WATER_DEER) return 3;
    return 0;
  }

  String habitatName(int habitat) {
    return new String[] {"초지", "관목·숲 가장자리", "울창한 숲", "물가 육지"}[habitat];
  }

  PVector landPosition(Species species) {
    // 전체 지도를 무한 재시도하지 않고, 선호 구역 표본 후 육지로 범위를 넓힌다.
    for (int attempt = 0; attempt < 1000; attempt++) {
      float x = random(2, 198), y = random(2, 148);
      if (isLand(x, y) && (species == null || attempt >= 500
        || habitatAt(x, y) == preferredHabitat(species))) return new PVector(x, y);
    }
    return new PVector(caveX, caveY + 5);
  }

  // 물을 가로질러 목표를 좇지 않도록 상하좌우 타일 경로의 다음 중심점을 구한다.
  PVector nextWaypoint(float x, float y, float targetX, float targetY) {
    if (clearPath(x, y, targetX, targetY)) return new PVector(targetX, targetY);
    int start = floor(y / tileSize) * columns + floor(x / tileSize);
    int goal = floor(targetY / tileSize) * columns + floor(targetX / tileSize);
    if (start < 0 || goal < 0 || start >= columns * rows || goal >= columns * rows) return null;
    int[] previous = new int[columns * rows];
    java.util.Arrays.fill(previous, -1);
    int[] queue = new int[previous.length];
    int head = 0, tail = 0;
    queue[tail++] = start;
    previous[start] = start;
    int[] dx = {1, -1, 0, 0}, dy = {0, 0, 1, -1};
    while (head < tail && previous[goal] < 0) {
      int current = queue[head++], column = current % columns, row = current / columns;
      for (int i = 0; i < 4; i++) {
        int nc = column + dx[i], nr = row + dy[i];
        if (nc < 0 || nr < 0 || nc >= columns || nr >= rows || !isLand((nc + 0.5f) * tileSize, (nr + 0.5f) * tileSize)) continue;
        int next = nr * columns + nc;
        if (previous[next] >= 0) continue;
        previous[next] = current;
        queue[tail++] = next;
      }
    }
    if (previous[goal] < 0) return null;
    int next = goal;
    while (next != start && previous[next] != start) next = previous[next];
    return new PVector((next % columns + 0.5f) * tileSize, (next / columns + 0.5f) * tileSize);
  }
}
