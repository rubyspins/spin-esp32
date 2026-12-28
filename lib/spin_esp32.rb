# frozen_string_literal: true

require_relative "spin_esp32/store"
require_relative "spin_esp32/wifi"
require_relative "spin_esp32/http"

if RUBY_ENGINE == "spinel"
  module SpinEsp32
    # The C side. Off the board every reading is 0, so programs also run on a computer.
    module Native
      ffi_source <<~C
        #ifdef ESP_PLATFORM
        extern unsigned spin_esp32_collections(void);
        extern unsigned spin_esp32_longest_collection_us(void);
        extern unsigned spin_esp32_free_heap(void);
        extern void spin_esp32_restart(void);
        #else
        unsigned spin_esp32_collections(void) { return 0; }
        unsigned spin_esp32_longest_collection_us(void) { return 0; }
        unsigned spin_esp32_free_heap(void) { return 0; }
        void spin_esp32_restart(void) { exit(0); }
        #endif
      C
      ffi_func :spin_esp32_collections, [], :uint32
      ffi_func :spin_esp32_longest_collection_us, [], :uint32
      ffi_func :spin_esp32_free_heap, [], :uint32
      ffi_func :spin_esp32_restart, [], :void
    end
  end
else
  module SpinEsp32
    module Native
      def self.spin_esp32_collections = 0
      def self.spin_esp32_longest_collection_us = 0
      def self.spin_esp32_free_heap = 0
      def self.spin_esp32_restart = exit
    end
  end
end

# The board under a Ruby program.
module SpinEsp32
  VERSION = "0.1.1"

  @init_count = (@init_count || 0) + 1

  # How many times this file has run: 1, whichever way the gem was required.
  def self.init_count = @init_count

  # Free bytes of heap, internal RAM and PSRAM together.
  def self.free_heap = Native.spin_esp32_free_heap

  # How often Ruby's garbage collector has run.
  def self.collections = Native.spin_esp32_collections

  # The longest time, in microseconds, one collection stopped the program.
  def self.longest_collection_us = Native.spin_esp32_longest_collection_us

  # Starts the program again from the beginning. Off the board it ends.
  def self.restart = Native.spin_esp32_restart
end
