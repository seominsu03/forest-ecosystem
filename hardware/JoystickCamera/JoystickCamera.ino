// Arduino Uno: VRx=A0, VRy=A1. SW is unused.
const byte JOYSTICK_X = A0;
const byte JOYSTICK_Y = A1;

void setup() {
  Serial.begin(115200);
}

void loop() {
  int x = analogRead(JOYSTICK_X);
  int y = analogRead(JOYSTICK_Y);
  // Packet: J,X,Y followed by newline, approximately 50 times/second.
  Serial.print("J,");
  Serial.print(x);
  Serial.print(",");
  Serial.println(y);
  delay(20);
}
