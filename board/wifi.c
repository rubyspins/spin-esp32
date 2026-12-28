/* The radio as a station: it finds networks and joins one. Nothing here waits. ESP-IDF tells on a task of its own how it
 * went, and Ruby asks. */
#include <stdio.h>
#include <string.h>
#include "esp_event.h"
#include "esp_netif.h"
#include "esp_wifi.h"

#define MOST 24

enum { QUIET, SEARCHING, SEARCHED, FAILED };

static volatile int running, search, joined, wanted;
static wifi_ap_record_t records[MOST];

static int done(const char *what, esp_err_t error) {
  if (error == ESP_OK) return 1;
  printf("[spin-esp32] wifi: %s: %s\n", what, esp_err_to_name(error));
  return 0;
}

static void join_again(void) {
  if (running && wanted && !joined && search != SEARCHING) esp_wifi_connect();
}

/* A network that is lost, or not there yet, is tried again until spin_esp32_wifi_leave. */
static void on_event(void *unused, esp_event_base_t base, int32_t event, void *data) {
  if (base == IP_EVENT) {
    joined = wanted;
  } else if (event == WIFI_EVENT_STA_START) {
    running = 1;
    join_again();
  } else if (event == WIFI_EVENT_STA_DISCONNECTED) {
    joined = 0;
    join_again();
  } else if (event == WIFI_EVENT_SCAN_DONE && search == SEARCHING) {
    search = ((wifi_event_sta_scan_done_t *)data)->status ? FAILED : SEARCHED;
    join_again();
  }
}

static int start(void) {
  static int started;
  if (started) return 1;
  wifi_init_config_t config = WIFI_INIT_CONFIG_DEFAULT();
  esp_err_t loop = esp_event_loop_create_default();
  if (!done("network", esp_netif_init()) || !done("events", loop == ESP_ERR_INVALID_STATE ? ESP_OK : loop)) return 0;
  if (!esp_netif_get_handle_from_ifkey("WIFI_STA_DEF")) esp_netif_create_default_wifi_sta();
  started = done("init", esp_wifi_init(&config)) && done("storage", esp_wifi_set_storage(WIFI_STORAGE_RAM)) &&
            done("events", esp_event_handler_register(WIFI_EVENT, ESP_EVENT_ANY_ID, on_event, NULL)) &&
            done("events", esp_event_handler_register(IP_EVENT, IP_EVENT_STA_GOT_IP, on_event, NULL)) &&
            done("mode", esp_wifi_set_mode(WIFI_MODE_STA)) && done("start", esp_wifi_start());
  return started;
}

/* The radio cannot search while it tries to join, so that pauses. A network it has joined stays. */
int spin_esp32_wifi_scan(void) {
  if (search == SEARCHING) return 1;
  if (!start()) return 0;
  search = SEARCHING;
  if (!joined) esp_wifi_disconnect();
  if (done("search", esp_wifi_scan_start(NULL, false))) return 1;
  search = FAILED;
  join_again();
  return 0;
}

int spin_esp32_wifi_scanning(void) { return search == SEARCHING; }

/* How many networks were found, the strongest first, or -1. Fetches them from the driver, which has them once. */
int spin_esp32_wifi_found(void) {
  uint16_t count = MOST;
  if (search != SEARCHED) return -1;
  search = QUIET;
  return done("networks", esp_wifi_scan_get_ap_records(&count, records)) ? count : -1;
}

const char *spin_esp32_wifi_name(int place) { return place >= 0 && place < MOST ? (const char *)records[place].ssid : ""; }

void spin_esp32_wifi_leave(void) {
  wanted = joined = 0;
  esp_wifi_disconnect();
}

int spin_esp32_wifi_join(const char *name, const char *password) {
  wifi_config_t config = {0};
  if (!start()) return 0;
  spin_esp32_wifi_leave();
  memcpy(config.sta.ssid, name, strnlen(name, sizeof config.sta.ssid));
  memcpy(config.sta.password, password, strnlen(password, sizeof config.sta.password));
  config.sta.pmf_cfg.capable = true;
  config.sta.sae_pwe_h2e = WPA3_SAE_PWE_BOTH;
  if (!done("join", esp_wifi_set_config(WIFI_IF_STA, &config))) return 0;
  wanted = 1;
  join_again();
  return 1;
}

int spin_esp32_wifi_joined(void) { return joined; }
