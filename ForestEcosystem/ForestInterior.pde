// 숲 내부 전용 배경. 실제 개체의 상대 위치만 내부 좌표로 옮겨 표시한다.
class ForestInterior {
  boolean open;
  final ArrayList<PVector> trees = new ArrayList<PVector>();
  final ArrayList<Integer> treeKinds = new ArrayList<Integer>();

  ForestInterior() {
    java.util.Random layout = new java.util.Random(120126L);
    for (int i = 0; i < 165; i++) {
      float x = 72 + layout.nextFloat() * 744;
      float y = 216 + layout.nextFloat() * 412;
      trees.add(new PVector(x, y));
      treeKinds.add(layout.nextBoolean() ? 0 : 1);
    }
  }

  boolean containsWorld(float x, float y) {
    return x >= 135 && x < 199 && y >= 80 && y < 145;
  }

  float insideX(float x) { return map(x, 135, 199, 112, 788); }
  float insideY(float y) { return map(y, 80, 145, 244, 598); }

  boolean entranceAt(Camera2D camera, float x, float y) {
    PVector position = camera.screenToWorld(x, y);
    return containsWorld(position.x, position.y);
  }

  boolean closeAt(float x, float y) {
    return x >= 752 && x <= 838 && y >= 145 && y <= 177;
  }

  long animalAt(float x, float y, SimulationSnapshot snapshot, List<Long> caveIds) {
    if (x < 66 || x >= 834 || y < 204 || y >= 644) return -1;
    long selected = -1;
    float nearest = 29;
    for (AnimalSnapshot animal : snapshot.animals) {
      if (!containsWorld(animal.x, animal.y) || caveIds.contains(animal.id)) continue;
      float distance = dist(x, y, insideX(animal.x), insideY(animal.y));
      if (distance < nearest) { nearest = distance; selected = animal.id; }
    }
    return selected;
  }

  void draw(SimulationSnapshot snapshot, List<Long> caveIds, MapScene scene,
            AnimalSprites sprites, long selected) {
    if (!open) return;
    int count = 0;
    for (AnimalSnapshot animal : snapshot.animals) {
      if (containsWorld(animal.x, animal.y) && !caveIds.contains(animal.id)) count++;
    }
    pushStyle();
    noStroke();
    fill(12, 19, 15, 180);
    rect(0, 65, 900, 675);
    fill(32, 54, 35);
    rect(40, 130, 820, 570, 12);
    fill(246, 245, 221);
    textAlign(LEFT, TOP);
    textSize(20);
    text("숲 내부 · 현재 " + count + "마리", 66, 151);
    fill(224, 229, 211);
    rect(752, 145, 86, 32, 4);
    fill(38, 64, 46);
    textSize(13);
    text("닫기", 776, 153);
    clip(66, 204, 768, 440);
    imageMode(CORNER);
    // 외부 지도를 확대하지 않고, 별도 내부 장면을 구성한다.
    for (int y = 204; y < 644; y += 32) {
      for (int x = 66; x < 834; x += 32) image(scene.ground, x, y, 32, 32);
    }
    imageMode(CENTER);
    for (PlantSnapshot plant : snapshot.plants) {
      if (plant.active && containsWorld(plant.x, plant.y)) {
        image(scene.food, insideX(plant.x), insideY(plant.y), 14, 14);
      }
    }
    ArrayList<SceneDepth> layers = new ArrayList<SceneDepth>();
    for (int i = 0; i < trees.size(); i++) layers.add(new SceneDepth(trees.get(i).y + 4, false, i));
    for (int i = 0; i < snapshot.animals.size(); i++) {
      AnimalSnapshot animal = snapshot.animals.get(i);
      if (containsWorld(animal.x, animal.y) && !caveIds.contains(animal.id)) {
        layers.add(new SceneDepth(insideY(animal.y), true, i));
      }
    }
    // 시야를 바닥 위에 먼저 그려 나무와 동물의 앞뒤 순서를 유지한다.
    for (AnimalSnapshot animal : snapshot.animals) {
      if (animal.id != selected || !containsWorld(animal.x, animal.y) || caveIds.contains(animal.id)) continue;
      pushMatrix();
      translate(insideX(animal.x), insideY(animal.y));
      scale(676.0f / 64, 354.0f / 65);
      noStroke();
      fill(40, 89, 138, 45);
      arc(0, 0, animal.visionRange * 2, animal.visionRange * 2,
        animal.directionRadians - animal.visionAngleRadians / 2,
        animal.directionRadians + animal.visionAngleRadians / 2, PIE);
      popMatrix();
    }
    Collections.sort(layers);
    for (SceneDepth item : layers) {
      if (!item.animal) {
        PVector tree = trees.get(item.index);
        PImage sprite = scene.decorations[treeKinds.get(item.index)];
        float treeHeight = 40 * (float)sprite.height / sprite.width;
        imageMode(CENTER);
        image(sprite, tree.x, tree.y - treeHeight / 2 + 4, 40, treeHeight);
        continue;
      }
      AnimalSnapshot animal = snapshot.animals.get(item.index);
      float x = insideX(animal.x), y = insideY(animal.y);
      pushMatrix();
      translate(x, y);
      scale(6);
      translate(-animal.x, -animal.y);
      if (!sprites.draw(animal)) {
        fill(180, 152, 100);
        ellipse(animal.x, animal.y, 4, 3);
      }
      popMatrix();
      if (animal.id == selected) {
        noFill();
        stroke(255, 239, 130);
        strokeWeight(2);
        ellipse(x, y, 62, 62);
        noStroke();
      }
    }
    noClip();
    fill(246, 245, 221);
    textSize(12);
    text(count == 0 ? "현재 숲 안에 있는 동물이 없습니다."
      : "숲 안의 동물을 클릭하면 개체 정보를 볼 수 있습니다.", 66, 662);
    popStyle();
  }
}
