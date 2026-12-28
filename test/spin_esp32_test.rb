# frozen_string_literal: true

require "spin_esp32"

puts "version=#{SpinEsp32::VERSION}"
puts "init_count=#{SpinEsp32.init_count}"
puts "free_heap=#{SpinEsp32.free_heap}"
puts "collections=#{SpinEsp32.collections}"
puts "longest_collection_us=#{SpinEsp32.longest_collection_us}"

store = SpinEsp32::Store.new("test")
puts "store=#{store.read("word", "none")} #{store.read_integer("count", 7)}"
puts "kept=#{store.write("word", "Привіт")} #{store.write_integer("count", -3)}"
puts "store=#{store.read("word", "none")} #{store.read_integer("count", 7)}"
store.delete("word")
puts "deleted=#{store.read("word").empty?}"
begin
  store.read("a key of 16 byte")
rescue ArgumentError => e
  puts e.message
end

wifi = SpinEsp32::Wifi.new
puts "wifi=#{wifi.scan} #{wifi.scanning?} #{wifi.found.nil?} #{wifi.join("Home", "secret")} #{wifi.joined?}"

http = SpinEsp32::Http.new
puts "http=#{http.request("GET", "https://example.com/")} #{http.request("POST", "https://example.com/", { "Accept" => "text/html" }, "{}")}"
puts "http=#{http.busy?} #{http.status} #{http.body.inspect} #{http.problem}"
