/* What a Ruby program needs around it on the board: a start, an end, and a clock on the collector. */
#include <errno.h>
#include <time.h>
#include <unistd.h>
#include <poll.h>
#include <stdio.h>
#include <stdint.h>
#include "esp_heap_caps.h"
#include "esp_system.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"

int spin_esp32_program(int argc, char **argv);
void __real_exit(int status) __attribute__((noreturn));
void __real_sp_gc_collect(void);
extern size_t sp_gc_bytes, sp_gc_threshold;
int __real_poll(struct pollfd *files, nfds_t count, int timeout);

static TaskHandle_t ruby_task;
static uint32_t collections, longest_us;
static uint64_t collecting_us;
static size_t failed_bytes, failed_block;

/* Spinel's next collection is when the survivors have doubled. The heap may be full by then, and ESP-IDF stops when it
 * finds no memory for its own needs. A quarter of what is free is the most to take before the next one. */
static void collect_in_time(void) {
  size_t latest = sp_gc_bytes + esp_get_free_heap_size() / 4;
  if (sp_gc_threshold > latest) sp_gc_threshold = latest;
}

void __wrap_sp_gc_collect(void) {
  int64_t start = esp_timer_get_time();
  __real_sp_gc_collect();
  uint32_t took = (uint32_t)(esp_timer_get_time() - start);
  collections++;
  collecting_us += took;
  if (took > longest_us) longest_us = took;
  collect_in_time();
}

unsigned spin_esp32_collections(void) { return collections; }
unsigned spin_esp32_longest_collection_us(void) { return longest_us; }
unsigned spin_esp32_free_heap(void) { return esp_get_free_heap_size(); }

/* Ruby only says "out of memory". The size tells a full heap from one request that is too large. It is told at the end:
 * most failures are followed by a collection and a second try, and printing takes memory. */
static void allocation_failed(size_t size, uint32_t caps, const char *function) {
  failed_bytes = size;
  failed_block = heap_caps_get_largest_free_block(caps);
}

static void finish(int status) {
  fflush(NULL);
  if (status && failed_bytes)
    printf("[spin-esp32] no memory for %u bytes, largest free block %u\n", (unsigned)failed_bytes, (unsigned)failed_block);
  printf("[spin-esp32] exit=%d collections=%u longest_us=%u total_us=%llu heap_free=%u heap_low=%u internal_low=%u stack_free=%u\n", status,
         (unsigned)collections, (unsigned)longest_us, (unsigned long long)collecting_us,
         (unsigned)esp_get_free_heap_size(), (unsigned)esp_get_minimum_free_heap_size(),
         (unsigned)heap_caps_get_minimum_free_size(MALLOC_CAP_INTERNAL),
         (unsigned)uxTaskGetStackHighWaterMark(NULL));
  fflush(stdout);
}

/* The end of Ruby is not the end of the firmware: ESP-IDF would restart. */
void __wrap_exit(int status) {
  if (xTaskGetCurrentTaskHandle() != ruby_task) __real_exit(status);
  finish(status);
  for (;;) vTaskSuspend(NULL);
}

/* ESP-IDF puts what is under 4 KB into the internal memory. Small as Ruby's objects are, they would fill it, and then there is
 * none for Wi-Fi, TLS and new tasks, which can use no other. So what Ruby's task asks for comes from the PSRAM, and nothing else:
 * the encryption reads its buffers past the processor. */
static int for_ruby(void) { return ruby_task && !xPortInIsrContext() && xTaskGetCurrentTaskHandle() == ruby_task; }

void *__real_malloc(size_t size);
void *__real_calloc(size_t count, size_t size);
void *__real_realloc(void *memory, size_t size);

void *__wrap_malloc(size_t size) {
  return for_ruby() ? heap_caps_malloc_prefer(size, 2, MALLOC_CAP_SPIRAM, MALLOC_CAP_DEFAULT) : __real_malloc(size);
}

void *__wrap_calloc(size_t count, size_t size) {
  return for_ruby() ? heap_caps_calloc_prefer(count, size, 2, MALLOC_CAP_SPIRAM, MALLOC_CAP_DEFAULT) : __real_calloc(count, size);
}

void *__wrap_realloc(void *memory, size_t size) {
  return for_ruby() ? heap_caps_realloc_prefer(memory, size, 2, MALLOC_CAP_SPIRAM, MALLOC_CAP_DEFAULT) : __real_realloc(memory, size);
}

void spin_esp32_restart(void) {
  puts("[spin-esp32] restart");
  fflush(NULL);
  esp_restart();
}

void spin_esp32_run(void) {
  char *argv[] = {"program", NULL};
  ruby_task = xTaskGetCurrentTaskHandle();
  setvbuf(stdout, NULL, _IOLBF, 256);
  heap_caps_register_failed_alloc_callback(allocation_failed);
  puts("[spin-esp32] start");
  finish(spin_esp32_program(1, argv));
}

/* The console always takes output, but ESP-IDF never says so. Ruby asks before each write to stderr. */
int __wrap_poll(struct pollfd *files, nfds_t count, int timeout) {
  int console = count == 1 && (files->fd == fileno(stdout) || files->fd == fileno(stderr));
  if (!console || !(files->events & POLLOUT)) return __real_poll(files, count, timeout);
  files->revents = POLLOUT;
  return 1;
}

/* ESP-IDF has usleep, which lets other tasks run, and no nanosleep. */
int nanosleep(const struct timespec *wanted, struct timespec *left) {
  if (wanted->tv_sec < 0 || wanted->tv_nsec < 0 || wanted->tv_nsec > 999999999L) {
    errno = EINVAL;
    return -1;
  }
  for (time_t second = 0; second < wanted->tv_sec; second++) usleep(1000000);
  usleep((useconds_t)((wanted->tv_nsec + 999) / 1000));
  if (left) left->tv_sec = 0, left->tv_nsec = 0;
  return 0;
}
