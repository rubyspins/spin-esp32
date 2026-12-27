// The firmware around a Ruby program. Ruby runs on the loop task, which owns all its memory.
#include <Arduino.h>

SET_LOOP_TASK_STACK_SIZE(32 * 1024);

extern "C" void spin_esp32_run(void);

void setup() { spin_esp32_run(); }

void loop() { delay(1000); }
