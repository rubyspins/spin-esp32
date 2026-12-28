# frozen_string_literal: true

# Joins a network and reads a page twice. In the emulator the network is called "Emulator"; for a board put yours here.
require "spin_esp32"

wifi = SpinEsp32::Wifi.new
abort "No radio here" unless wifi.join("Emulator", "")

100.times { sleep 0.1 unless wifi.joined? }
abort "No network" unless wifi.joined?

http = SpinEsp32::Http.new
2.times do
  http.request("GET", "https://example.com/", { "Accept" => "text/html" })
  waits = 0
  while http.busy?
    sleep 0.01
    waits += 1
  end
  puts "#{http.status} #{http.body.include?("Example Domain")} #{http.problem} (Ruby went on #{waits} times)"
end
http.request("GET", "https://expired.badssl.com/")
sleep 0.05 while http.busy?
http.request("GET", "https://self-signed.badssl.com/")
sleep 0.05 while http.busy?
puts "a server without a proper certificate: #{http.status} #{http.problem}"
