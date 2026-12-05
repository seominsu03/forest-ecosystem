// Uno/Nano: connect momentary switches between the indicated pins and GND.
const uint8_t BUTTON_PINS[] = {2, 3, 4, 5, 6, 7, 8, 9};
const char BUTTON_COMMANDS[] = {'0', '1', '2', '3', '4', '5', '6', 'P'};
const uint8_t BUTTON_COUNT = sizeof(BUTTON_PINS) / sizeof(BUTTON_PINS[0]);
const uint8_t JOYSTICK_ENABLE_PIN = 10;
const unsigned long DEBOUNCE_MS = 35;

struct ButtonState {
  bool sample;
  bool stable;
  unsigned long changedAt;
};

ButtonState buttons[BUTTON_COUNT];
bool joystickArmed = false;

void setup() {
  Serial.begin(115200);
  pinMode(JOYSTICK_ENABLE_PIN, INPUT_PULLUP);
  for (uint8_t i = 0; i < BUTTON_COUNT; i++) {
    pinMode(BUTTON_PINS[i], INPUT_PULLUP);
    bool pressed = digitalRead(BUTTON_PINS[i]) == LOW;
    buttons[i] = {pressed, pressed, millis()};
  }
}

void readButtons() {
  unsigned long now = millis();
  for (uint8_t i = 0; i < BUTTON_COUNT; i++) {
    bool pressed = digitalRead(BUTTON_PINS[i]) == LOW;
    ButtonState &button = buttons[i];
    if (pressed != button.sample) {
      button.sample = pressed;
      button.changedAt = now;
    }
    if (pressed != button.stable && now - button.changedAt >= DEBOUNCE_MS) {
      button.stable = pressed;
      if (pressed) Serial.println(BUTTON_COMMANDS[i]);
    }
  }
}

void readJoystick() {
  if (digitalRead(JOYSTICK_ENABLE_PIN) != LOW) {
    joystickArmed = false;
    return;
  }
  int axis = analogRead(A0);
  if (axis >= 400 && axis <= 625) {
    joystickArmed = true;
  } else if (joystickArmed && (axis < 280 || axis > 745)) {
    Serial.println(axis < 280 ? 'L' : 'R');
    joystickArmed = false;
  }
}

void loop() {
  readButtons();
  readJoystick();
  delay(4);
}
