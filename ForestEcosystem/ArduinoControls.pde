// USB 시리얼은 줄바꿈으로 끝나는 ASCII 명령 한 글자를 받는다.
class ArduinoControls {
  private Serial connection;
  private int selectedPort = -1;
  private int pendingByte = -1;

  ArduinoControls() {
    registerMethod("dispose", this);
  }

  void nextPort(SimulationControls controls) {
    close();
    try {
      String[] ports = Serial.list();
      if (ports.length == 0) {
        selectedPort = -1;
        controls.lastRequest = "연결 가능한 아두이노 포트 없음";
        return;
      }
      if (++selectedPort >= ports.length) {
        selectedPort = -1;
        controls.lastRequest = "아두이노 연결 해제";
        return;
      }
      String name = ports[selectedPort];
      connection = new Serial(ForestEcosystem.this, name, 115200);
      connection.clear();
      controls.lastRequest = "아두이노 포트 " + name;
    } catch (RuntimeException | LinkageError error) {
      close();
      controls.lastRequest = "아두이노 포트를 열 수 없음";
    }
  }

  void poll(SimulationControls controls) {
    if (connection == null) return;
    for (int remaining = 128; remaining > 0; remaining--) {
      int incoming;
      try {
        if (connection.available() == 0) return;
        incoming = connection.read();
      } catch (RuntimeException error) {
        close();
        controls.lastRequest = "아두이노 연결 끊김";
        return;
      }
      acceptByte(incoming, controls);
    }
  }

  void acceptByte(int incoming, SimulationControls controls) {
    if (incoming < 0 || incoming == '\r') return;
    if (incoming == '\n') {
      if (pendingByte >= 0) {
        controls.hardwareCommand((char) pendingByte);
        controls.connect(controls.source.snapshot(), controls.source);
      }
      pendingByte = -1;
    } else {
      pendingByte = pendingByte == -1 ? incoming : -2;
    }
  }

  private void close() {
    if (connection != null) connection.stop();
    connection = null;
    pendingByte = -1;
  }

  public void dispose() {
    close();
  }
}
