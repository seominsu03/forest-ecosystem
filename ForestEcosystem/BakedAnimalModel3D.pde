// Local GLB conversion output. Runtime needs only Processing and Java standard classes.
// Files contain original geometry/UVs plus baked source or procedural animation frames.
class BakedAnimalModel3D {
  final String folder;
  final ArrayList<BakedAnimalPart3D> parts = new ArrayList<BakedAnimalPart3D>();
  final java.util.HashMap<String, BakedAnimalClip3D> clips = new java.util.HashMap<String, BakedAnimalClip3D>();
  boolean available;
  String problem = "";
  int vertices;

  BakedAnimalModel3D(String key) {
    folder = "models3d/" + key + "/";
    try {
      JSONObject meta = loadJSONObject(folder + "model.json");
      if (meta == null || meta.getInt("version") != 1) throw new RuntimeException("model.json 누락/버전 불일치");
      vertices = meta.getInt("vertexCount");
      JSONArray materials = meta.getJSONArray("materials");
      JSONArray geometry = meta.getJSONArray("parts");
      int offset = 0;
      for (int i = 0; i < geometry.size(); i++) {
        JSONObject item = geometry.getJSONObject(i);
        JSONObject material = materials.getJSONObject(item.getInt("material"));
        parts.add(new BakedAnimalPart3D(item, material, folder, offset));
        offset += item.getInt("count");
      }
      JSONObject clipObjects = meta.getJSONObject("clips");
      for (String name : new String[]{"idle", "walk", "run", "graze", "eat", "sit"}) {
        if (!clipObjects.hasKey(name)) continue;
        JSONObject info = clipObjects.getJSONObject(name);
        byte[] raw = loadBytes(folder + info.getString("file"));
        int frames = info.getInt("frames");
        long expected = (long)frames * vertices * 6 * 4;
        if (raw == null || raw.length != expected) throw new RuntimeException(name + " 프레임 데이터 크기 불일치");
        java.nio.FloatBuffer buffer = java.nio.ByteBuffer.wrap(raw).order(java.nio.ByteOrder.BIG_ENDIAN).asFloatBuffer();
        float[] values = new float[buffer.remaining()]; buffer.get(values);
        // Reject corrupt/incorrect-endian coordinates before they reach OpenGL.
        for (int i = 0; i < values.length; i++) {
          float value = values[i];
          if (Float.isNaN(value) || Float.isInfinite(value)
              || abs(value) > (i % 6 < 3 ? 100.0f : 1.01f)) {
            throw new RuntimeException(name + " 좌표/법선 손상 (바이트 순서 확인), 항목 " + i);
          }
        }
        clips.put(name, new BakedAnimalClip3D(values, frames, info.getFloat("duration")));
      }
      if (!clips.containsKey("walk") || offset != vertices) throw new RuntimeException("보행 또는 정점 구성 누락");
      available = true;
    } catch (Exception e) {
      problem = e.getMessage(); parts.clear(); clips.clear();
      println("외부 3D 모델 로딩 실패 [" + key + "]: " + problem);
    }
  }

  String chooseClip(AnimalSnapshot animal, boolean moving) {
    if (!moving) return "idle";
    if (animal.state == AnimalState.FLEE || animal.state == AnimalState.CHASE) return "run";
    return "walk";
  }

  void draw(PGraphics g, String clipName, float cycle) {
    BakedAnimalClip3D clip = clips.get(clipName);
    if (clip == null) clip = clips.get("idle");
    if (!available || clip == null) return;
    float frame = ((cycle % 1 + 1) % 1) * clip.frames;
    int first = (int)frame, next = (first + 1) % clip.frames;
    float fraction = frame - first;
    int stride = vertices * 6;
    for (BakedAnimalPart3D part : parts) part.draw(g, clip.values, first * stride, next * stride, fraction);
  }

  float duration(String name) {
    BakedAnimalClip3D clip = clips.get(name);
    return clip == null ? 1 : clip.duration;
  }
}

class BakedAnimalClip3D {
  final float[] values;
  final int frames;
  final float duration;
  BakedAnimalClip3D(float[] values, int frames, float duration) {
    this.values = values; this.frames = frames; this.duration = max(.01f, duration);
  }
}

class BakedAnimalPart3D {
  final PShape shape;
  final int[] indices;
  final int offset;
  boolean initialized;
  int previousFirst = -1, previousNext = -1;
  float previousFraction = -1;

  BakedAnimalPart3D(JSONObject geometry, JSONObject material, String folder, int offset) {
    this.offset = offset;
    indices = geometry.getJSONArray("indices").getIntArray();
    float[] uv = geometry.getJSONArray("uv").getFloatArray();
    int[] colors = material.getJSONArray("color").getIntArray();
    int[] vertexColors = geometry.hasKey("color") ? geometry.getJSONArray("color").getIntArray() : null;
    PImage texture = null;
    String textureName = material.getString("texture", "");
    if (!textureName.equals("")) {
      texture = loadImage(folder + textureName);
      if (texture == null) throw new RuntimeException("텍스처 누락: " + textureName);
    }
    boolean mutedFur = folder.equals("models3d/roe_deer/") || folder.equals("models3d/leopard_cat/");
    shape = createShape();
    shape.beginShape(TRIANGLES); shape.noStroke();
    if (mutedFur) { shape.specular(0); shape.emissive(0); shape.shininess(1); }
    if (texture != null) { shape.textureMode(NORMAL); shape.texture(texture); }
    for (int i = 0; i < indices.length; i++) {
      int index = indices[i];
      float r = colors[0], greenValue = colors[1], b = colors[2];
      if (vertexColors != null) {
        r *= vertexColors[index * 3] / 255.0f;
        greenValue *= vertexColors[index * 3 + 1] / 255.0f;
        b *= vertexColors[index * 3 + 2] / 255.0f;
      }
      if (mutedFur) {
        r *= 0.88f; greenValue *= 0.88f; b *= 0.88f;
        // Tint does not initialize ambient material. Explicitly avoid inherited white ambient.
        shape.ambient(r * 0.38f, greenValue * 0.38f, b * 0.38f);
      }
      if (texture != null) shape.tint(r, greenValue, b);
      else shape.fill(r, greenValue, b);
      shape.normal(0, -1, 0);
      if (texture != null) shape.vertex(0, 0, 0, uv[index * 2], uv[index * 2 + 1]);
      else shape.vertex(0, 0, 0);
    }
    shape.endShape();
  }

  void draw(PGraphics g, float[] frames, int first, int next, float u) {
    if (!initialized || first != previousFirst || next != previousNext || abs(u - previousFraction) > .0001f) {
      for (int i = 0; i < indices.length; i++) {
        int a = first + (offset + indices[i]) * 6;
        int b = next + (offset + indices[i]) * 6;
        shape.setVertex(i, lerp(frames[a], frames[b], u), lerp(frames[a + 1], frames[b + 1], u), lerp(frames[a + 2], frames[b + 2], u));
        float nx = lerp(frames[a + 3], frames[b + 3], u);
        float ny = lerp(frames[a + 4], frames[b + 4], u);
        float nz = lerp(frames[a + 5], frames[b + 5], u);
        float length = max(.00001f, sqrt(nx * nx + ny * ny + nz * nz));
        shape.setNormal(i, nx / length, ny / length, nz / length);
      }
      initialized = true; previousFirst = first; previousNext = next; previousFraction = u;
    }
    g.shape(shape);
  }
}
