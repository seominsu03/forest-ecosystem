// Original procedural triangle meshes. No external model or texture is required.
// Local coordinates: +X forward, -Y up, Z left/right. Parts retain separate pivots.
class RabbitModel3D {
  final PShape coat, head, cheek, muzzle, haunch, foreleg, hindleg, foot;
  final PShape ear, innerEar, tail, eye, glint, nose;
  final java.util.HashMap<Long, RabbitGait3D> gaits = new java.util.HashMap<Long, RabbitGait3D>();
  long runId = Long.MIN_VALUE;
  boolean running;

  RabbitModel3D() {
    coat = mesh(1.28f, 0.77f, 0.69f, 12, 8, color(133, 113, 89), 17);
    head = mesh(0.59f, 0.58f, 0.46f, 12, 8, color(151, 130, 103), 29);
    cheek = mesh(0.38f, 0.28f, 0.37f, 10, 6, color(177, 158, 129), 31);
    muzzle = mesh(0.25f, 0.19f, 0.29f, 10, 6, color(194, 180, 155), 37);
    haunch = mesh(0.62f, 0.62f, 0.40f, 10, 7, color(137, 117, 92), 41);
    foreleg = mesh(0.16f, 0.31f, 0.16f, 8, 5, color(144, 123, 97), 43);
    hindleg = mesh(0.20f, 0.24f, 0.18f, 8, 5, color(147, 125, 98), 47);
    foot = mesh(0.39f, 0.14f, 0.18f, 8, 5, color(167, 145, 115), 53);
    ear = mesh(0.22f, 0.80f, 0.14f, 8, 7, color(117, 99, 80), 59);
    innerEar = mesh(0.14f, 0.60f, 0.035f, 8, 6, color(167, 132, 123), 61);
    tail = mesh(0.32f, 0.30f, 0.29f, 9, 6, color(216, 208, 189), 67);
    eye = mesh(0.11f, 0.13f, 0.045f, 9, 6, color(35, 28, 21), 71);
    glint = mesh(0.029f, 0.032f, 0.018f, 6, 4, color(245, 237, 216), 73);
    nose = mesh(0.07f, 0.065f, 0.13f, 7, 5, color(111, 78, 70), 79);
  }

  // Build once, share across all rabbits. Flat face normals give actual faceted geometry.
  PShape mesh(float rx, float ry, float rz, int sides, int rings, int shade, int seed) {
    PShape result = createShape();
    result.beginShape(TRIANGLES);
    result.noStroke();
    java.util.Random random = new java.util.Random(seed);
    for (int row = 0; row < rings; row++) {
      for (int column = 0; column < sides; column++) {
        PVector a = point(row, column, rings, sides, rx, ry, rz);
        PVector b = point(row + 1, column, rings, sides, rx, ry, rz);
        PVector c = point(row + 1, column + 1, rings, sides, rx, ry, rz);
        PVector d = point(row, column + 1, rings, sides, rx, ry, rz);
        if (row < rings - 1) face(result, a, b, c, shade, random);
        if (row > 0) face(result, a, c, d, shade, random);
      }
    }
    result.endShape();
    return result;
  }

  PVector point(int row, int column, int rings, int sides, float rx, float ry, float rz) {
    float latitude = PI * row / rings;
    float longitude = TWO_PI * column / sides;
    return new PVector(rx * sin(latitude) * cos(longitude), -ry * cos(latitude),
      rz * sin(latitude) * sin(longitude));
  }

  void face(PShape target, PVector a, PVector b, PVector c, int shade, java.util.Random random) {
    PVector normal = PVector.sub(b, a).cross(PVector.sub(c, a));
    if (normal.magSq() < 0.00000001f) return;
    normal.normalize();
    // Ensure the normal points away from this centered convex mesh.
    if (normal.dot(PVector.add(PVector.add(a, b), c)) < 0) {
      PVector swap = b; b = c; c = swap; normal.mult(-1);
    }
    float variation = random.nextFloat() * 16 - 8;
    target.fill(constrain(red(shade) + variation, 0, 255),
      constrain(green(shade) + variation, 0, 255), constrain(blue(shade) + variation, 0, 255));
    target.normal(normal.x, normal.y, normal.z);
    target.vertex(a.x, a.y, a.z); target.vertex(b.x, b.y, b.z); target.vertex(c.x, c.y, c.z);
  }

  void update(SimulationSnapshot snapshot, List<CavePlacement> cavePositions) {
    running = snapshot.state == SimulationState.RUNNING;
    if (runId != snapshot.runId) { gaits.clear(); runId = snapshot.runId; }
    java.util.HashSet<Long> present = new java.util.HashSet<Long>();
    for (AnimalSnapshot animal : snapshot.animals) {
      present.add(animal.id);
      float x = animal.x, z = animal.y;
      boolean inCave = false;
      for (CavePlacement item : cavePositions) if (item.id == animal.id) {
        x = item.x; z = item.y; inCave = true; break;
      }
      RabbitGait3D gait = gaits.get(animal.id);
      if (gait == null) {
        gait = new RabbitGait3D(x, z, snapshot.step, inCave);
        gait.heading = animal.directionRadians; gait.previousHeading = gait.heading;
        gaits.put(animal.id, gait);
      }
      if (gait.step != snapshot.step) {
        float distance = dist(gait.x, gait.z, x, z);
        boolean moving = snapshot.state == SimulationState.RUNNING && animal.state != AnimalState.REST
          && gait.inCave == inCave && distance > 0.0001f && distance < 10;
        gait.previousX = moving ? gait.x : x;
        gait.previousZ = moving ? gait.z : z;
        gait.previousHeading = gait.heading;
        float turn = atan2(sin(animal.directionRadians - gait.heading), cos(animal.directionRadians - gait.heading));
        gait.heading += turn;
        gait.moving = moving;
        gait.previousPhase = gait.phase;
        if (moving) {
          float strideRate = animal.species == Species.HARE ? 2.7f
            : animal.species == Species.VOLE ? 5.4f
            : animal.species == Species.MARTEN ? 4.0f : 3.4f;
          gait.phase += distance * strideRate;
        }
        gait.phaseStarted = millis();
        gait.phaseDuration = max(1, (float)(50.0 / Math.max(0.01, snapshot.speedMultiplier)));
        gait.x = x; gait.z = z; gait.step = snapshot.step; gait.inCave = inCave;
      }
      if (snapshot.state != SimulationState.RUNNING || animal.state == AnimalState.REST) gait.moving = false;
    }
    gaits.keySet().retainAll(present);
  }

  void part(PGraphics g, PShape shape, float x, float y, float z) {
    g.pushMatrix(); g.translate(x, y, z); g.shape(shape); g.popMatrix();
  }

  void draw(PGraphics g, AnimalSnapshot animal) {
    RabbitGait3D gait = gaits.get(animal.id);
    float phase = gait == null ? 0 : gait.phase;
    if (gait != null && gait.moving) {
      float progress = constrain((millis() - gait.phaseStarted) / gait.phaseDuration, 0, 1);
      phase = lerp(gait.previousPhase, gait.phase, progress);
    }
    float swing = gait != null && gait.moving ? 1 : 0;
    drawPose(g, phase, swing, animal.state == AnimalState.REST);
  }

  void drawPreview(PGraphics g) {
    drawPose(g, (float)((millis() / 1050.0) * TWO_PI), 1, false);
  }

  // One loop: settle -> crouch -> push off -> airborne -> front-foot landing.
  // Cubic easing makes each pose join without a sharp change in angular velocity.
  float hopChannel(float phase, float a, float b, float c, float d, float e) {
    float t = ((phase / TWO_PI) % 1 + 1) % 1;
    float[] times = {0, 0.16f, 0.32f, 0.58f, 0.80f, 1};
    float[] values = {a, b, c, d, e, a};
    for (int i = 0; i < 5; i++) if (t <= times[i + 1]) {
      float u = (t - times[i]) / (times[i + 1] - times[i]);
      u = u * u * (3 - 2 * u);
      return lerp(values[i], values[i + 1], u);
    }
    return a;
  }

  void drawPose(PGraphics g, float phase, float swing, boolean resting) {
    float lift = hopChannel(phase, 0, -0.035f, 0.12f, 0.29f, 0.035f) * swing;
    float pitch = hopChannel(phase, 0, -0.025f, -0.09f, 0.015f, 0.065f) * swing;
    float frontAngle = hopChannel(phase, 0, 0.14f, -0.25f, 0.52f, -0.27f) * swing;
    float rearAngle = hopChannel(phase, 0, 0.30f, -0.52f, 0.48f, 0.10f) * swing;
    float earLag = hopChannel(phase, 0, 0.035f, 0.12f, -0.055f, 0.07f) * swing;
    g.pushMatrix();
    // Low compact silhouette: short forelegs and folded hind legs, never deer-like stilts.
    g.translate(0, (resting ? 0.14f : 0) - lift, 0);
    g.rotateZ(pitch);
    part(g, coat, -0.23f, -1.04f, 0);
    part(g, tail, -1.49f, -0.90f + lift * 0.08f, 0);
    for (int side = -1; side <= 1; side += 2) {
      float z = side * 0.48f;
      // Both rear legs push together; a small offset avoids a rigid mirrored look.
      float sideOffset = side < 0 ? -0.025f * swing : 0.025f * swing;
      g.pushMatrix(); g.translate(-0.81f, -0.75f, z);
      g.rotateZ(rearAngle * 0.32f); part(g, haunch, 0, 0, 0); g.popMatrix();
      g.pushMatrix(); g.translate(0.57f, -0.64f, z * 0.78f);
      g.rotateZ(frontAngle + sideOffset);
      part(g, foreleg, 0, 0.26f, 0);
      part(g, foot, 0.14f, 0.48f, 0);
      g.popMatrix();
      g.pushMatrix(); g.translate(-0.82f, -0.43f, z);
      g.rotateZ(rearAngle - sideOffset);
      part(g, hindleg, 0.15f, 0.12f, 0);
      part(g, foot, 0.28f, 0.27f, 0);
      g.popMatrix();
    }
    g.pushMatrix(); g.translate(0.83f, -1.53f, 0);
    g.rotateZ(resting ? 0.10f : -pitch * 0.65f);
    part(g, head, 0, 0, 0);
    part(g, cheek, 0.25f, 0.24f, 0);
    part(g, muzzle, 0.48f, 0.23f, 0);
    part(g, nose, 0.70f, 0.19f, 0);
    for (int side = -1; side <= 1; side += 2) {
      part(g, eye, 0.23f, -0.09f, side * 0.416f);
      part(g, glint, 0.26f, -0.13f, side * 0.457f);
      g.pushMatrix(); g.translate(-0.13f, -0.39f, side * 0.25f);
      g.rotateX(side * (resting ? 0.34f : 0.16f)); g.rotateZ(-0.14f + earLag);
      part(g, ear, 0, -0.66f, 0);
      part(g, innerEar, 0.025f, -0.65f, side * 0.12f);
      g.popMatrix();
    }
    g.popMatrix();
    g.popMatrix();
  }
}

class RabbitGait3D {
  float x, z, previousX, previousZ, heading, previousHeading, phase, previousPhase;
  float phaseDuration = 50;
  int phaseStarted;
  long step;
  boolean moving, inCave;
  RabbitGait3D(float x, float z, long step, boolean inCave) {
    this.x = x; this.z = z; previousX = x; previousZ = z;
    this.step = step; this.inCave = inCave;
  }
}
