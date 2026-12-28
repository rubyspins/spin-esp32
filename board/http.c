/* One HTTP or HTTPS request at a time, on a task of its own: ESP-IDF's client waits, and Ruby must not. Ruby asks when it is over. */
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "esp_crt_bundle.h"
#include "esp_heap_caps.h"
#include "esp_http_client.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"

#define STACK (10 * 1024)
#define LONGEST (512 * 1024)
#define PATIENCE 10000 /* ms */

/* method, url, headers as "Name: value" lines, body */
enum { METHOD, URL, HEADERS, BODY, PARTS };

static atomic_int busy;
static char *asked[PARTS], *last[PARTS];
static char *answer;
static size_t length;
static int status, too_long;
static char problem[64];
/* The connection of the last GET. The same question again, as when somebody polls, needs no new handshake. */
static esp_http_client_handle_t kept;

static esp_err_t on_event(esp_http_client_event_t *event) {
  if (event->event_id != HTTP_EVENT_ON_DATA || event->data_len <= 0) return ESP_OK;
  size_t wanted = length + event->data_len;
  char *room = wanted > LONGEST ? NULL : heap_caps_realloc_prefer(answer, wanted + 1, 2, MALLOC_CAP_SPIRAM, MALLOC_CAP_DEFAULT);
  if (!room) {
    too_long = 1;
    return ESP_FAIL;
  }
  answer = room;
  memcpy(answer + length, event->data, event->data_len);
  length = wanted;
  answer[length] = 0;
  return ESP_OK;
}

static void drop(void) {
  if (kept) esp_http_client_cleanup(kept);
  kept = NULL;
}

static esp_http_client_method_t method_of(const char *name) {
  if (!strcmp(name, "POST")) return HTTP_METHOD_POST;
  if (!strcmp(name, "PUT")) return HTTP_METHOD_PUT;
  if (!strcmp(name, "PATCH")) return HTTP_METHOD_PATCH;
  if (!strcmp(name, "DELETE")) return HTTP_METHOD_DELETE;
  return HTTP_METHOD_GET;
}

static esp_err_t open_client(void) {
  esp_http_client_config_t config = {
      .url = asked[URL],
      .method = method_of(asked[METHOD]),
      .timeout_ms = PATIENCE,
      .disable_auto_redirect = true,
      .event_handler = on_event,
      .crt_bundle_attach = esp_crt_bundle_attach,
      .buffer_size_tx = 2048,
      .keep_alive_enable = true,
  };
  kept = esp_http_client_init(&config);
  if (!kept) return ESP_ERR_INVALID_ARG;
  char *rest = NULL, *lines = strdup(asked[HEADERS]);
  for (char *line = lines ? strtok_r(lines, "\n", &rest) : NULL; line; line = strtok_r(NULL, "\n", &rest)) {
    char *value = strchr(line, ':');
    if (!value) continue;
    *value++ = 0;
    esp_http_client_set_header(kept, line, value + strspn(value, " "));
  }
  free(lines);
  if (*asked[BODY]) esp_http_client_set_post_field(kept, asked[BODY], strlen(asked[BODY]));
  return ESP_OK;
}

static esp_err_t perform(void) {
  length = 0;
  too_long = 0;
  if (answer) *answer = 0;
  esp_err_t error = kept ? ESP_OK : open_client();
  return error == ESP_OK ? esp_http_client_perform(kept) : error;
}

static int asked_before(void) {
  for (int part = 0; part < PARTS; part++)
    if (!last[part] || strcmp(asked[part], last[part])) return 0;
  return kept != NULL;
}

static void work(void *unused) {
  int again = asked_before();
  if (!again) drop();
  esp_err_t error = perform();
  /* The server may have closed the connection in the meantime. */
  if (error != ESP_OK && again) {
    drop();
    error = perform();
  }
  int answered = kept ? esp_http_client_get_status_code(kept) : 0;
  /* ESP-IDF calls a 401 that it cannot answer an error. It is an answer. */
  status = error == ESP_OK || answered == 401 ? answered : 0;
  snprintf(problem, sizeof problem, "%s", status ? "" : too_long ? "the answer is too long" : esp_err_to_name(error));
  if (error != ESP_OK || strcmp(asked[METHOD], "GET") || *asked[BODY]) drop();
  for (int part = 0; part < PARTS; part++) {
    free(last[part]);
    last[part] = asked[part];
  }
  atomic_store(&busy, 0);
  vTaskDelete(NULL);
}

static int refuse(const char *why) {
  for (int part = 0; part < PARTS; part++) free(asked[part]);
  snprintf(problem, sizeof problem, "%s", why);
  status = 0;
  atomic_store(&busy, 0);
  return 0;
}

int spin_esp32_http_request(const char *method, const char *url, const char *headers, const char *body) {
  const char *parts[PARTS] = {method, url, headers, body};
  int missing = 0;
  if (atomic_exchange(&busy, 1)) return 0;
  for (int part = 0; part < PARTS; part++) missing |= !(asked[part] = strdup(parts[part]));
  if (missing) return refuse("no memory");
  /* Beside Wi-Fi, on the core that Ruby does not use. */
  return xTaskCreatePinnedToCore(work, "http", STACK, NULL, 1, NULL, 0) == pdPASS ? 1 : refuse("no memory for a task");
}

int spin_esp32_http_busy(void) { return atomic_load(&busy); }
int spin_esp32_http_status(void) { return atomic_load(&busy) ? 0 : status; }
const char *spin_esp32_http_body(void) { return atomic_load(&busy) || !answer ? "" : answer; }
const char *spin_esp32_http_problem(void) { return atomic_load(&busy) ? "" : problem; }
