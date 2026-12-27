# frozen_string_literal: true

module SpinEsp32
  if RUBY_ENGINE == "spinel"
    # The C side of Wifi. Off the board there is no radio.
    module WifiNative
      ffi_source <<~C
        #ifdef ESP_PLATFORM
        extern int spin_esp32_wifi_scan(void);
        extern int spin_esp32_wifi_scanning(void);
        extern int spin_esp32_wifi_found(void);
        extern const char *spin_esp32_wifi_name(int place);
        extern int spin_esp32_wifi_join(const char *name, const char *password);
        extern int spin_esp32_wifi_joined(void);
        extern void spin_esp32_wifi_leave(void);
        #else
        int spin_esp32_wifi_scan(void) { return 0; }
        int spin_esp32_wifi_scanning(void) { return 0; }
        int spin_esp32_wifi_found(void) { return -1; }
        const char *spin_esp32_wifi_name(int place) { return ""; }
        int spin_esp32_wifi_join(const char *name, const char *password) { return 0; }
        int spin_esp32_wifi_joined(void) { return 0; }
        void spin_esp32_wifi_leave(void) {}
        #endif
      C
      ffi_func :spin_esp32_wifi_scan, [], :bool
      ffi_func :spin_esp32_wifi_scanning, [], :bool
      ffi_func :spin_esp32_wifi_found, [], :int
      ffi_func :spin_esp32_wifi_name, [:int], :str
      ffi_func :spin_esp32_wifi_join, %i[str str], :bool
      ffi_func :spin_esp32_wifi_joined, [], :bool
      ffi_func :spin_esp32_wifi_leave, [], :void
    end
  else
    module WifiNative
      def self.spin_esp32_wifi_scan = false
      def self.spin_esp32_wifi_scanning = false
      def self.spin_esp32_wifi_found = -1
      def self.spin_esp32_wifi_name(_place) = ""
      def self.spin_esp32_wifi_join(_name, _password) = false
      def self.spin_esp32_wifi_joined = false
      def self.spin_esp32_wifi_leave = nil
    end
  end

  # The board's Wi-Fi, for a network with a name and a password. Nothing here waits: start something, go on, and ask later.
  # It keeps nothing: see Store. Off the board there is no radio, and every start answers false.
  class Wifi
    # Starts a search for networks. False when the radio refuses; the console says why.
    def scan = WifiNative.spin_esp32_wifi_scan

    # Whether the search goes on. It takes some seconds.
    def scanning? = WifiNative.spin_esp32_wifi_scanning

    # The names a search has found, the strongest first, or nil when it failed. Each search answers once.
    def found
      count = WifiNative.spin_esp32_wifi_found
      return nil if count < 0

      Array.new(count) { |place| WifiNative.spin_esp32_wifi_name(place) }.reject(&:empty?).uniq
    end

    # Leaves the network it is in, and tries this one until it is there or `leave` is called; a network that is lost is
    # tried again as well. password: "" for an open network. False when the radio refuses.
    def join(name, password = "") = WifiNative.spin_esp32_wifi_join(name, password)

    # Whether the board is in the network and has an address there.
    def joined? = WifiNative.spin_esp32_wifi_joined

    def leave = WifiNative.spin_esp32_wifi_leave
  end
end
