# frozen_string_literal: true

require "spin_esp32"

puts "version=#{SpinEsp32::VERSION}"
puts "init_count=#{SpinEsp32.init_count}"
puts "free_heap=#{SpinEsp32.free_heap}"
puts "collections=#{SpinEsp32.collections}"
puts "longest_collection_us=#{SpinEsp32.longest_collection_us}"
