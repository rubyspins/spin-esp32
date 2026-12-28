/* The emulator has no radio, but an OpenCores Ethernet card with a way to this computer, 10.0.2.2, and the internet. Here it is a
 * Wi-Fi network called "Emulator", in place of ../wifi.c. */
#include <stdio.h>
#include <string.h>
#include "esp_event.h"
#include "esp_netif.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"

#define CARD(offset) (*(volatile uint32_t *)(0x600CD000 + (offset)))
#define MODE CARD(0x00)
#define SENDING CARD(0x20) /* how many of the 128 descriptors are for sending */
#define DESCRIPTOR(place) CARD(0x400 + (place) * 8)
#define FRAME(place) CARD(0x404 + (place) * 8)
#define ON 0x3        /* sends and receives */
#define ANY 0x20      /* frames for any address */
#define CHECKSUMS 0xA400 /* full duplex, with checksums and padding */
#define READY 0x8000
#define LAST 0x2000
#define SEALED 0x1800 /* padding and checksum */
#define FRAMES 8
#define LARGEST 1536

static uint8_t incoming[FRAMES][LARGEST] __attribute__((aligned(4))), outgoing[LARGEST] __attribute__((aligned(4)));
static esp_netif_t *card;
static volatile int joined;
static int found;

static void on_address(void *unused, esp_event_base_t base, int32_t event, void *data) { joined = 1; }

static esp_err_t transmit(void *unused, void *frame, size_t size) {
  while (DESCRIPTOR(0) & READY) vTaskDelay(1);
  if (size > LARGEST) return ESP_FAIL;
  memcpy(outgoing, frame, size);
  FRAME(0) = (uint32_t)outgoing;
  DESCRIPTOR(0) = size << 16 | READY | LAST | SEALED;
  return ESP_OK;
}

static void release(void *unused, void *frame) { free(frame); }

static void receive(void *unused) {
  for (int place = 0;; vTaskDelay(1)) {
    for (; !(DESCRIPTOR(1 + place) & READY); place = (place + 1) % FRAMES) {
      size_t size = DESCRIPTOR(1 + place) >> 16;
      void *frame = malloc(size);
      if (frame) {
        memcpy(frame, incoming[place], size);
        esp_netif_receive(card, frame, size, frame);
      }
      DESCRIPTOR(1 + place) = READY | (place == FRAMES - 1 ? LAST : 0);
    }
  }
}

static esp_err_t attach(esp_netif_t *netif, void *driver) {
  esp_netif_driver_ifconfig_t calls = {.handle = driver, .transmit = transmit, .driver_free_rx_buffer = release};
  ((esp_netif_driver_base_t *)driver)->netif = netif;
  return esp_netif_set_driver_config(netif, &calls);
}

static void plug_in(void) {
  static esp_netif_driver_base_t driver = {.post_attach = attach};
  uint8_t address[6] = {0x52, 0x54, 0, 0x12, 0x34, 0x56};
  esp_netif_config_t config = ESP_NETIF_DEFAULT_ETH();
  if (card) return;
  esp_netif_init();
  esp_event_loop_create_default();
  esp_event_handler_register(IP_EVENT, IP_EVENT_ETH_GOT_IP, on_address, NULL);
  card = esp_netif_new(&config);
  esp_netif_attach(card, &driver);
  esp_netif_set_mac(card, address);
  SENDING = 1;
  for (int place = 0; place < FRAMES; place++) {
    FRAME(1 + place) = (uint32_t)incoming[place];
    DESCRIPTOR(1 + place) = READY | (place == FRAMES - 1 ? LAST : 0);
  }
  MODE = ON | ANY | CHECKSUMS;
  xTaskCreate(receive, "ethernet", 4096, NULL, 5, NULL);
  esp_netif_action_start(card, NULL, 0, NULL);
}

int spin_esp32_wifi_scan(void) { return found = 1; }
int spin_esp32_wifi_scanning(void) { return 0; }
int spin_esp32_wifi_found(void) { return found ? found-- : -1; }
const char *spin_esp32_wifi_name(int place) { return "Emulator"; }
int spin_esp32_wifi_joined(void) { return joined; }

void spin_esp32_wifi_leave(void) {
  if (joined) esp_netif_action_disconnected(card, NULL, 0, NULL);
  joined = 0;
}

int spin_esp32_wifi_join(const char *name, const char *password) {
  spin_esp32_wifi_leave();
  if (strcmp(name, "Emulator")) return 1;
  plug_in();
  esp_netif_action_connected(card, NULL, 0, NULL);
  return 1;
}
