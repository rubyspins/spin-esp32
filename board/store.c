/* Values that stay when the power is off, in the board's NVS partition. The layout is that of Arduino's Preferences. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include "nvs.h"

static int done(const char *key, esp_err_t error) {
  if (error == ESP_OK || error == ESP_ERR_NVS_NOT_FOUND) return 1;
  printf("[spin-esp32] store: %s: %s\n", key, esp_err_to_name(error));
  return 0;
}

/* What a change did is only safe after the commit. */
static int commit(nvs_handle_t store, const char *key, esp_err_t error) {
  if (error == ESP_OK) error = nvs_commit(store);
  nvs_close(store);
  return done(key, error);
}

const char *spin_esp32_store_read(const char *space, const char *key, const char *otherwise) {
  static char *text;
  nvs_handle_t store;
  size_t size = 0;
  if (nvs_open(space, NVS_READONLY, &store) != ESP_OK) return otherwise;
  esp_err_t error = nvs_get_str(store, key, NULL, &size);
  char *room = error == ESP_OK ? realloc(text, size) : NULL;
  if (room) {
    text = room;
    error = nvs_get_str(store, key, text, &size);
  }
  nvs_close(store);
  return room && error == ESP_OK ? text : otherwise;
}

int spin_esp32_store_write(const char *space, const char *key, const char *text) {
  nvs_handle_t store;
  esp_err_t error = nvs_open(space, NVS_READWRITE, &store);
  return error == ESP_OK ? commit(store, key, nvs_set_str(store, key, text)) : done(key, error);
}

int spin_esp32_store_read_integer(const char *space, const char *key, int otherwise) {
  nvs_handle_t store;
  int32_t number = otherwise;
  if (nvs_open(space, NVS_READONLY, &store) != ESP_OK) return otherwise;
  if (nvs_get_i32(store, key, &number) != ESP_OK) number = otherwise;
  nvs_close(store);
  return number;
}

int spin_esp32_store_write_integer(const char *space, const char *key, int number) {
  nvs_handle_t store;
  esp_err_t error = nvs_open(space, NVS_READWRITE, &store);
  return error == ESP_OK ? commit(store, key, nvs_set_i32(store, key, number)) : done(key, error);
}

int spin_esp32_store_delete(const char *space, const char *key) {
  nvs_handle_t store;
  esp_err_t error = nvs_open(space, NVS_READWRITE, &store);
  return error == ESP_OK ? commit(store, key, nvs_erase_key(store, key)) : done(key, error);
}
