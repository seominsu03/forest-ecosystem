class Camera2D {
  float x, y, scale;

  void reset(float viewportWidth, float viewportHeight) {
    scale = min(viewportWidth / EcosystemConfig.MAP_WIDTH, viewportHeight / EcosystemConfig.MAP_HEIGHT);
    x = (viewportWidth - EcosystemConfig.MAP_WIDTH * scale) / 2;
    y = (viewportHeight - EcosystemConfig.MAP_HEIGHT * scale) / 2;
  }

  void pan(float dx, float dy) {
    x += dx;
    y += dy;
  }

  void zoomAt(float mouseX, float mouseY, float wheel) {
    float mapX = (mouseX - x) / scale;
    float mapY = (mouseY - y) / scale;
    scale = constrain(scale * pow(1.15f, -wheel), 1.5f, 18);
    x = mouseX - mapX * scale;
    y = mouseY - mapY * scale;
  }
}
