# frozen_string_literal: true

require "spin_esp32"

puts "version=#{SpinEsp32::VERSION}"
puts "init_count=#{SpinEsp32.init_count}"
puts "ascii=#{SpinEsp32.label("ruby")}"
puts "trimmed=#{SpinEsp32.label("  spinel  ")}"
puts "unicode=#{SpinEsp32.label("ルビー ruby")}"
puts "tags=#{SpinEsp32.join_tags(["ruby", "", "  ", "ルビー", nil, "native"])}"
puts "empty_tags=#{SpinEsp32.join_tags([])}"

begin
  SpinEsp32.label("   ")
  puts "blank_error=missed"
rescue ArgumentError => e
  puts "blank_error=#{e.message}"
end

begin
  SpinEsp32.label(nil)
  puts "nil_error=missed"
rescue ArgumentError => e
  puts "nil_error=#{e.message}"
end
