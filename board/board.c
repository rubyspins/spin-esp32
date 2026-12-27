/* What a Ruby program needs around it on the board: a start, an end, and a clock on the collector. */
#include <stdio.h>
#include <stdint.h>
#include "esp_system.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"

int spin_esp32_program(int argc, char **argv);
void __real_exit(int status) __attribute__((noreturn));
void __real_sp_gc_collect(void);

static TaskHandle_t ruby_task;
static uint32_t collections, longest_us;
static uint64_t collecting_us;

void __wrap_sp_gc_collect(void) {
  int64_t start = esp_timer_get_time();
  __real_sp_gc_collect();
  uint32_t took = (uint32_t)(esp_timer_get_time() - start);
  collections++;
  collecting_us += took;
  if (took > longest_us) longest_us = took;
}

unsigned spin_esp32_collections(void) { return collections; }
unsigned spin_esp32_longest_collection_us(void) { return longest_us; }
unsigned spin_esp32_free_heap(void) { return esp_get_free_heap_size(); }

static void finish(int status) {
  fflush(NULL);
  printf("[spin-esp32] exit=%d collections=%u longest_us=%u total_us=%llu heap_free=%u heap_low=%u stack_free=%u\n", status,
         (unsigned)collections, (unsigned)longest_us, (unsigned long long)collecting_us,
         (unsigned)esp_get_free_heap_size(), (unsigned)esp_get_minimum_free_heap_size(),
         (unsigned)uxTaskGetStackHighWaterMark(NULL));
  fflush(stdout);
}

/* The end of Ruby is not the end of the firmware: ESP-IDF would restart. */
void __wrap_exit(int status) {
  if (xTaskGetCurrentTaskHandle() != ruby_task) __real_exit(status);
  finish(status);
  for (;;) vTaskSuspend(NULL);
}

void spin_esp32_run(void) {
  char *argv[] = {"program", NULL};
  ruby_task = xTaskGetCurrentTaskHandle();
  setvbuf(stdout, NULL, _IOLBF, 256);
  puts("[spin-esp32] start");
  finish(spin_esp32_program(1, argv));
}
