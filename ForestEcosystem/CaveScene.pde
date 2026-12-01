// 공통 Snapshot을 바꾸지 않고 은신처에 있는 동일 개체의 ID만 추가로 읽는다.
interface CaveDataSource extends ViewDataSource {
  List<Long> caveAnimalIds();
  List<CavePlacement> cavePlacements();
}

class CavePlacement {
  final long id;
  final float x, y;
  CavePlacement(long id, float x, float y) { this.id = id; this.x = x; this.y = y; }
}

class CaveScene {
  List<CavePlacement> placements = Collections.emptyList();
  boolean open;
  final PImage floorTile, wallTile;

  CaveScene() {
    PImage interior = read("cave/interior.png");
    floorTile = interior != null && interior.width >= 152 && interior.height >= 237
      ? interior.get(136, 221, 16, 16) : null;
    wallTile = interior != null && interior.width >= 152 && interior.height >= 16
      ? interior.get(136, 0, 16, 16) : null;
  }

  PImage read(String path) {
    return new java.io.File(dataPath(path)).isFile() ? loadImage(path) : null;
  }

  void drawEntrance() {
    pushStyle();
    imageMode(CORNER);
    float x = forestTerrain.caveX, bottom = forestTerrain.cliffBottom;
    noStroke();
    // 지도 위쪽 전체를 가로지르는 하나의 절벽. 이동 판정도 같은 높이를 쓴다.
    fill(83, 86, 78);
    rect(0, 0, 200, bottom);
    // 고정 난수로 암석 덩어리와 균열을 구성해 프레임마다 무늬가 바뀌지 않는다.
    java.util.Random rock = new java.util.Random(20261201L);
    for (int i = 0; i < 100; i++) {
      float rx = rock.nextFloat() * 200;
      float ry = 7 + rock.nextFloat() * 18;
      float rw = 3 + rock.nextFloat() * 9;
      float rh = 3 + rock.nextFloat() * 7;
      int shade = 76 + rock.nextInt(57);
      fill(shade, shade + 2, shade - 9);
      beginShape();
      vertex(rx - rw * 0.5f, ry);
      vertex(rx - rw * 0.1f, max(5, ry - rh));
      vertex(min(200, rx + rw * 0.45f), max(5, ry - rh * 0.7f));
      vertex(min(200, rx + rw * 0.6f), min(bottom, ry + rh * 0.35f));
      vertex(rx, min(bottom, ry + rh * 0.65f));
      endShape(CLOSE);
    }
    stroke(53, 61, 53);
    strokeWeight(0.45f);
    noFill();
    for (int i = 0; i < 27; i++) {
      float rx = 2 + rock.nextFloat() * 195;
      float ry = 9 + rock.nextFloat() * 7;
      beginShape();
      vertex(rx, ry);
      vertex(rx - 1.2f, ry + 2.2f);
      vertex(rx + 0.8f, ry + 4.1f);
      vertex(rx - 1.6f, min(bottom - 1, ry + 7));
      endShape();
    }
    noStroke();
    fill(88, 123, 47);
    beginShape();
    vertex(0, 0);
    vertex(200, 0);
    for (int edgeX = 200; edgeX >= 0; edgeX -= 2) {
      vertex(edgeX, 6 + rock.nextFloat() * 4);
    }
    endShape(CLOSE);
    fill(112, 145, 56);
    for (int i = 0; i < 65; i++) {
      float gx = rock.nextFloat() * 200;
      float gy = 4 + rock.nextFloat() * 4;
      triangle(gx, gy + 1, gx + 0.7f, gy - 1, gx + 1.4f, gy + 1);
    }
    // 바위 틈을 따라 열린 비대칭 입구. 벽돌 테두리와 진입로는 그리지 않는다.
    fill(58, 63, 53);
    beginShape();
    vertex(x - 6, bottom);
    vertex(x - 6.5f, bottom - 5);
    vertex(x - 4, bottom - 11);
    vertex(x + 1, bottom - 13);
    vertex(x + 5.5f, bottom - 9);
    vertex(x + 6, bottom);
    endShape(CLOSE);
    fill(15, 21, 17);
    beginShape();
    vertex(x - 4, bottom);
    vertex(x - 4.2f, bottom - 5);
    vertex(x - 2.4f, bottom - 9.5f);
    vertex(x + 0.6f, bottom - 10.5f);
    vertex(x + 3.5f, bottom - 7);
    vertex(x + 4, bottom);
    endShape(CLOSE);
    popStyle();
  }

  boolean entranceAt(Camera2D camera, float x, float y) {
    PVector world = camera.screenToWorld(x, y);
    return abs(world.x - forestTerrain.caveX) <= 7
      && world.y >= forestTerrain.cliffBottom - 12 && world.y <= forestTerrain.cliffBottom + 5;
  }

  boolean closeAt(float x, float y) {
    return x >= 752 && x <= 838 && y >= 145 && y <= 177;
  }

  float slotX(int slot) { return map(placements.get(slot).x, 0, 100, 110, 790); }
  float slotY(int slot) { return map(placements.get(slot).y, 0, 60, 238, 612); }

  long animalAt(float x, float y, List<Long> ids) {
    for (int i = placements.size() - 1; i >= 0; i--) {
      if (abs(x - slotX(i)) < 30 && abs(y - slotY(i)) < 30) return placements.get(i).id;
    }
    return -1;
  }

  void drawInterior(SimulationSnapshot snapshot, List<Long> ids, AnimalSprites sprites, long selected) {
    if (!open) return;
    pushStyle();
    imageMode(CORNER);
    noStroke();
    fill(12, 19, 15, 180);
    rect(0, 65, 900, 675);
    fill(49, 44, 37);
    rect(40, 130, 820, 570, 12);
    for (int row = 0; row < 14; row++) {
      for (int column = 0; column < 24; column++) {
        float x = 66 + column * 32, y = 204 + row * 32;
        boolean edge = row == 0 || row == 13 || column == 0 || column == 23;
        PImage tile = edge ? wallTile : floorTile;
        if (tile != null) image(tile, x, y, 32, 32);
        else {
          fill(edge ? color(91, 88, 77) : color(106, 82, 52));
          rect(x, y, 32, 32);
        }
      }
    }
    textAlign(LEFT, TOP);
    fill(255, 243, 214);
    textSize(20);
    text("동굴 내부 · 대륙밭쥐 " + ids.size() + "마리", 66, 151);
    fill(224, 229, 211);
    rect(752, 145, 86, 32, 4);
    fill(38, 64, 46);
    textSize(13);
    text("닫기", 764, 153);
    for (int slot = 0; slot < placements.size(); slot++) {
      AnimalSnapshot occupant = null;
      for (AnimalSnapshot animal : snapshot.animals) {
        if (animal.id == placements.get(slot).id) { occupant = animal; break; }
      }
      if (occupant == null) continue;
      pushMatrix();
      translate(slotX(slot), slotY(slot));
      scale(6);
      translate(-occupant.x, -occupant.y);
      if (!sprites.draw(occupant)) {
        fill(140, 115, 80);
        ellipse(occupant.x, occupant.y, 4, 3);
      }
      popMatrix();
      noFill();
      stroke(occupant.id == selected ? color(255, 239, 130) : color(148, 133, 100));
      ellipse(slotX(slot), slotY(slot), 70, 70);
      noStroke();
      fill(255, 243, 214);
      textSize(12);
      text("#" + occupant.id + (occupant.state == AnimalState.REST ? " · 휴식" : " · 자리로 이동"), slotX(slot) - 32, slotY(slot) + 35);
    }
    fill(255, 243, 214);
    textSize(12);
    text(ids.isEmpty() ? "현재 동굴에서 쉬는 개체가 없습니다." : "동물을 클릭하면 오른쪽에 같은 개체의 정보를 표시합니다.", 66, 662);
    popStyle();
  }
}
