#include <LiquidCrystal_I2C.h>
#include <Control_Surface.h>
#include "USB.h"

constexpr uint8_t CAP_PIN = 1;
constexpr uint32_t RESET_HOLD_MS = 5000;
constexpr uint32_t SAMPLE_MS = 10;
constexpr uint8_t CC_NUMBER = 16;
constexpr bool SHOW_TOUCH_READINGS = false;

constexpr uint8_t SDA_PIN = 8;
constexpr uint8_t SCL_PIN = 9;

constexpr uint8_t ENCODER_COUNT = 5;
constexpr uint8_t ENCODER_PINS[ENCODER_COUNT][2] = {
  { 4, 5 },
  { 6, 7 },
  { 15, 16 },
  { 17, 18 },
  { 10, 11 },
};
constexpr uint8_t ENCODER_CC = 20;
constexpr int STEPS_PER_CLICK = 4;

constexpr uint8_t PUSH_PINS[ENCODER_COUNT] = { 12, 13, 14, 21, 47 };
constexpr uint8_t PUSH_CC = 30;
constexpr uint32_t DEBOUNCE_MS = 20;

char text[33] = "      .dec            imal      ";
bool redraw = false;
uint32_t cap_input = 0;
uint32_t cap_floor = 0;
uint32_t cap_ceiling = 0;
uint8_t cc_value = 0;

volatile int encoder_steps[ENCODER_COUNT];
volatile uint8_t encoder_state[ENCODER_COUNT];

LiquidCrystal_I2C lcd(0x27, 16, 2);
USBMIDI_Interface midi;

struct LcdMessages : MIDI_Callbacks {
  void onSysExMessage(MIDI_Interface &, SysExMessage msg) override {
    if (SHOW_TOUCH_READINGS || msg.length != 35 || msg.data[1] != 0x7D) return;
    memcpy(text, msg.data + 2, 32);
    redraw = true;
  }
} lcd_messages;

void IRAM_ATTR read_encoder(void *arg) {
  static const DRAM_ATTR int8_t table[16] = { 0, -1, 1, 0, 1, 0, 0, -1, -1, 0, 0, 1, 0, 1, -1, 0 };
  int i = (int)(intptr_t)arg;
  uint8_t pins = (digitalRead(ENCODER_PINS[i][0]) << 1) | digitalRead(ENCODER_PINS[i][1]);
  encoder_steps[i] += table[(encoder_state[i] << 2) | pins];
  encoder_state[i] = pins;
}

void setup_encoders() {
  for (int i = 0; i < ENCODER_COUNT; i++) {
    for (int pin : ENCODER_PINS[i]) pinMode(pin, INPUT_PULLUP);
    pinMode(PUSH_PINS[i], INPUT_PULLUP);
    delay(1);
    encoder_state[i] = (digitalRead(ENCODER_PINS[i][0]) << 1) | digitalRead(ENCODER_PINS[i][1]);
    for (int pin : ENCODER_PINS[i]) attachInterruptArg(pin, read_encoder, (void *)(intptr_t)i, CHANGE);
  }
}

void handle_encoders() {
  for (int i = 0; i < ENCODER_COUNT; i++) {
    noInterrupts();
    int clicks = encoder_steps[i] / STEPS_PER_CLICK;
    encoder_steps[i] -= clicks * STEPS_PER_CLICK;
    interrupts();
    if (clicks == 0) continue;
    midi.sendControlChange({ uint8_t(ENCODER_CC + i), Channel_1 }, uint8_t(64 + constrain(clicks, -63, 63)));
  }
}

void handle_pushes() {
  static bool pressed[ENCODER_COUNT];
  static uint32_t changed_at[ENCODER_COUNT];
  for (int i = 0; i < ENCODER_COUNT; i++) {
    bool down = digitalRead(PUSH_PINS[i]) == LOW;
    if (down == pressed[i] || millis() - changed_at[i] < DEBOUNCE_MS) continue;
    pressed[i] = down;
    changed_at[i] = millis();
    midi.sendControlChange({ uint8_t(PUSH_CC + i), Channel_1 }, down ? 127 : 0);
  }
}

void draw_lcd() {
  lcd.setCursor(0, 0);
  lcd.Print::write(text, 16);
  lcd.setCursor(0, 1);
  lcd.Print::write(text + 16, 16);
}

void setup() {
  Wire.begin(SDA_PIN, SCL_PIN);
  lcd.init();
  lcd.backlight();
  draw_lcd();
  USB.manufacturerName("buymyhubs");
  USB.productName("ABACUS 2.decimal");
  USB.serialNumber("2.1");

  Control_Surface.begin();
  midi.setCallbacks(lcd_messages);
  setup_encoders();

  touchRead(CAP_PIN);
  delay(100);
  cap_input = touchRead(CAP_PIN);
  reset_calibration();
}

void reset_calibration() {
  cap_floor = cap_input;
  cap_ceiling = cap_floor + cap_floor / 5;
}

void send_cc(uint8_t value) {
  cc_value = value;
  midi.sendControlChange({CC_NUMBER, Channel_1}, cc_value);
}

void handle_capacitance() {
  static uint32_t last_sample = 0;
  static uint32_t touch_start = 0;
  static uint32_t release_level = 0;
  static bool touching = false;
  static bool wait_release = false;

  uint32_t now = millis();
  if (now - last_sample < SAMPLE_MS) return;
  last_sample = now;
  cap_input = (cap_input * 3 + touchRead(CAP_PIN)) / 4;

  if (wait_release) {
    if (cap_input < release_level) {
      wait_release = false;
      reset_calibration();
    }
    return;
  }

  cap_floor = min(cap_floor, cap_input);
  cap_ceiling = max(cap_ceiling, max(cap_input, cap_floor + cap_floor / 5));
  uint32_t low = cap_floor + (cap_ceiling - cap_floor) / 10;
  uint8_t value = cap_input <= low ? 0 : map(cap_input, low, cap_ceiling, 0, 127);

  if (value != cc_value && (abs(value - cc_value) > 1 || value == 0 || value == 127)) {
    send_cc(value);
  }

  if (value < 64) {
    touching = false;
  } else if (!touching) {
    touching = true;
    touch_start = now;
  } else if (now - touch_start >= RESET_HOLD_MS) {
    touching = false;
    wait_release = true;
    release_level = low + (cap_ceiling - low) / 4;
    send_cc(0);
  }
}

void show_readings() {
  if (!SHOW_TOUCH_READINGS) return;
  static uint32_t last_show = 0;
  if (millis() - last_show < 200) return;
  last_show = millis();
  char line[17];
  snprintf(line, sizeof(line), "%7lu %8lu", (unsigned long)cap_input, (unsigned long)cap_ceiling);
  memcpy(text, line, 16);
  redraw = true;
}

void loop() {
  handle_capacitance();
  handle_encoders();
  handle_pushes();
  show_readings();
  if (redraw) {
    draw_lcd();
    redraw = false;
  }
  Control_Surface.loop();
}
