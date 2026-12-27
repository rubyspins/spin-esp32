# frozen_string_literal: true

# Counts how often it was started, and restarts twice. In the emulator and on the board the count survives that.
require "spin_esp32"

store = SpinEsp32::Store.new("example")
starts = store.read_integer("starts") + 1
store.write_integer("starts", starts)
puts "start #{starts}, last word: #{store.read("word", "none")}"
store.write("word", "Привіт #{starts}")
SpinEsp32.restart if starts < 3
store.delete("starts")
store.delete("word")
puts "forgotten: #{store.read_integer("starts")} #{store.read("word", "none")}"
