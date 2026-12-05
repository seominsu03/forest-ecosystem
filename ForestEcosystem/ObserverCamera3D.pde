// 지도 좌표 (x,y)를 P3D (x,-높이,y)로 투영한다. 생태 좌표는 바꾸지 않는다.
class ObserverCamera3D {
  float centerX = 100, centerZ = 82, distance = 245;
  float yaw = -0.35f, pitch = 0.85f;
  PVector eye = new PVector(), target = new PVector();
  float followAngle;
  float thirdYaw,thirdPitch=0.45f,thirdDistance=10;
  boolean thirdReady;
  boolean trackingReady;
  String space = "";
  long previousNanos = System.nanoTime();
  final float fov = PI / 3;

  void reset() {
    centerX = 100; centerZ = 82; distance = 245;
    yaw = -0.35f; pitch = 0.85f;
    trackingReady = false;
  }

  void apply(PGraphics canvas, AnimalSnapshot followed, PVector localPosition, String nextSpace, boolean firstPerson) {
    long now = System.nanoTime();
    float dt = constrain((float)((now - previousNanos) / 1000000000.0), 0, 0.1f);
    previousNanos = now;
    if (followed == null) {
      eye.set(centerX + sin(yaw) * cos(pitch) * distance,
        -sin(pitch) * distance, centerZ + cos(yaw) * cos(pitch) * distance);
      target.set(centerX, 0, centerZ);
      trackingReady = false;
    } else {
      float x = localPosition == null ? followed.x : localPosition.x;
      float z = localPosition == null ? followed.y : localPosition.y;
      float eyeHeight = followed.species == Species.VOLE ? 1.15f
        : followed.species == Species.HARE ? 1.5f
        : followed.species == Species.ROE_DEER || followed.species == Species.WATER_DEER ? 3.3f : 1.9f;
      float alpha = 1 - exp(-10 * dt);
      boolean initialize=!trackingReady || !space.equals(nextSpace);
      if(firstPerson) {
        if(initialize) {eye.set(x,-eyeHeight,z);followAngle=followed.directionRadians;}
        else {
          eye.x=lerp(eye.x,x,alpha);eye.y=lerp(eye.y,-eyeHeight,alpha);eye.z=lerp(eye.z,z,alpha);
          float turn=atan2(sin(followed.directionRadians-followAngle),cos(followed.directionRadians-followAngle));
          followAngle+=turn*alpha;
        }
        target.set(eye.x+cos(followAngle)*20,eye.y+0.4f,eye.z+sin(followAngle)*20);
      } else {
        if(!thirdReady) {
          thirdYaw=PI-0.25f;thirdPitch=0.45f;
          thirdDistance=followed.species==Species.ROE_DEER || followed.species==Species.WATER_DEER?12:8;
          thirdReady=true;
        }
        // Preserve the user-selected angle relative to the animal heading.
        float bearing=followed.directionRadians+thirdYaw;
        float tx=x,ty=-eyeHeight*0.65f,tz=z;
        float ex=tx+cos(bearing)*cos(thirdPitch)*thirdDistance;
        float ey=ty-sin(thirdPitch)*thirdDistance;
        float ez=tz+sin(bearing)*cos(thirdPitch)*thirdDistance;
        if(initialize) {eye.set(ex,ey,ez);target.set(tx,ty,tz);}
        else {eye.set(lerp(eye.x,ex,alpha),lerp(eye.y,ey,alpha),lerp(eye.z,ez,alpha));
          target.set(lerp(target.x,tx,alpha),lerp(target.y,ty,alpha),lerp(target.z,tz,alpha));}
      }
      trackingReady=true;space=nextSpace;
    }
    canvas.perspective(fov, (float)canvas.width / canvas.height, 0.12f, 1600);
    canvas.camera(eye.x, eye.y, eye.z, target.x, target.y, target.z, 0, 1, 0);
  }

  void pan(float dx, float dy) {
    float sensitivity = distance / 700;
    centerX = constrain(centerX - (cos(yaw) * dx + sin(yaw) * dy) * sensitivity, 0, 200);
    centerZ = constrain(centerZ + (sin(yaw) * dx - cos(yaw) * dy) * sensitivity, 0, 150);
  }

  void orbit(float dx, float dy) {
    yaw -= dx * 0.008f;
    pitch = constrain(pitch + dy * 0.006f, 0.25f, 1.35f);
  }

  void orbitFollow(float dx,float dy) {
    thirdYaw-=dx*0.008f;
    thirdPitch=constrain(thirdPitch+dy*0.006f,0.15f,1.25f);
  }
  void zoomFollow(float count) {thirdDistance=constrain(thirdDistance*pow(1.12f,count),5,28);}

  void zoom(float count) { distance = constrain(distance * pow(1.12f, count), 35, 420); }

  PVector groundAt(float x, float y, float viewWidth, float viewHeight) {
    PVector forward = PVector.sub(target, eye).normalize();
    PVector right = forward.cross(new PVector(0, 1, 0)).normalize();
    PVector down = right.cross(forward).normalize();
    float u = (2 * x / viewWidth - 1) * tan(fov / 2) * viewWidth / viewHeight;
    float v = (2 * y / viewHeight - 1) * tan(fov / 2);
    PVector ray = forward.copy().add(right.mult(u)).add(down.mult(v));
    if (abs(ray.y) < 0.0001f) return null;
    float t = -eye.y / ray.y;
    if (t <= 0) return null;
    return new PVector(eye.x + ray.x * t, eye.z + ray.z * t);
  }
}
