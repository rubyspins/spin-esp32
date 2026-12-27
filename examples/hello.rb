# frozen_string_literal: true

puts "Hello from Ruby"
puts [3, 1, 2].sort.inspect
puts format("%.2f", 1.5 * 2)

begin
  Integer("seven")
rescue ArgumentError => e
  puts e.message
end
