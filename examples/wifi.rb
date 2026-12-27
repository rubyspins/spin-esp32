# frozen_string_literal: true

# Shows the networks around. Needs a board: the emulator has no radio.
require "spin_esp32"

wifi = SpinEsp32::Wifi.new
abort "No radio here" unless wifi.scan

sleep 0.1 while wifi.scanning?
puts wifi.found || "The search failed"
