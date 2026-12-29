# spin-esp32

Ruby programs as firmware for the ESP32-S3. [Spinel](https://github.com/matz/spinel) compiles the Ruby to C, and the
Arduino ESP32 core turns it into an image. There is no interpreter on the board.

**Early work.** The examples run in Espressif's emulator. On a real board, an ESP32-S3 with 16 MB of flash and 8 MB of OPI PSRAM, a
program with a display, touch and Wi-Fi runs, and the collector's longest pause in `examples/churn.rb` was 17 ms. No other board has
been tried, and there is no API for pins, I2C or displays.

## Set up

- Ruby 3.4 or later, and `gem install spin-esp32`.
- A built checkout of Spinel: the release `2026.12.22.1`, or [our fork](https://github.com/rubyspins/spinel) from commit `57bee475a0` on.
  Set `SPINEL_ROOT` to it, or have its `spinel` on `PATH`. matz/spinel after that release does not build for the board yet:
  its `lib/sp_net.c` needs `SCM_RIGHTS`, which ESP-IDF does not have.
- `arduino-cli core install esp32:esp32@3.3.10`. The core is looked for in `~/Library/Arduino15` and `~/.arduino15`; set `ARDUINO_DATA` if it is elsewhere.
- For the emulator, `qemu-system-xtensa` from [Espressif's QEMU](https://github.com/espressif/qemu/releases): set `SPIN_ESP32_QEMU` to it.

## Use

```sh
spin-esp32 qemu examples/hello.rb     # build, and run in the emulator
spin-esp32 build examples/hello.rb    # build for the board
spin-esp32 flash examples/hello.rb    # build, and write it to the board
spin-esp32 monitor                    # the board's console
```

Options after `--` go to Spinel; `--link FILE` adds an object or an archive that is compiled for the ESP32-S3. Everything is built in `build/esp32` of the current directory; the first build also
compiles Spinel's runtime, which is kept there.

The board needs OPI PSRAM. Say how much flash it has, or 4 MB is assumed: `spin-esp32 flash --flash-size 16 app.rb`.
When flashing fails with noise on the line, take a lower speed: `--speed 230400`.

| Flash | Room for a program |
| --- | --- |
| 4 MB | 3 MB |
| 8 MB | 3.2 MB, twice |
| 16 MB | 6.25 MB, twice |

The second place is for updates over the air, which the gem does not do yet.

```ruby
require "spin_esp32"

SpinEsp32.free_heap                # bytes
SpinEsp32.collections              # how often the garbage collector ran
SpinEsp32.longest_collection_us    # its longest pause
```

On a computer these answer 0, so a program also runs there.

### Values that stay

```ruby
store = SpinEsp32::Store.new("clock")    # names and keys have 15 bytes at most
store.write("zone", "Asia/Tokyo")        # true, or false when the board could not keep it
store.read("zone", "UTC")                # "UTC" when there is none
store.write_integer("alarm", 730)
store.read_integer("alarm", 0)
store.delete("alarm")
```

They are in the board's flash, as Arduino's `Preferences` keeps them, so each finds what the other has written. On a computer they stay until the
program ends. `SpinEsp32.restart` starts the program again.

### Wi-Fi

```ruby
wifi = SpinEsp32::Wifi.new
wifi.scan                      # starts a search; ask wifi.scanning? until it is over
wifi.found                     # the names, the strongest first, or nil
wifi.join("Home", "secret")    # tries until wifi.joined?, and again when the network is lost
wifi.leave
```

Nothing here waits, so a screen goes on meanwhile. Don't use it together with Arduino's `WiFi`. The emulator has no radio.
There the only network is `Emulator`, without a password: a cable to this computer, which is `10.0.2.2`, and to the internet.

### HTTPS

```ruby
http = SpinEsp32::Http.new
http.request("GET", "https://example.com/", {"Accept" => "text/html"})   # starts it; false when another one goes on
http.busy?                     # go on with something else until it is false
http.status                    # 200, or 0 without an answer
http.body                      # 512 KB at most
http.problem                   # why there is no answer, or ""
```

The body of a request is the fourth argument. The board has one request at a time and gives up after 10 seconds of silence. It follows no redirect,
and keeps the connection when the same `GET` comes again. Certificates are checked against those of Mozilla, but not their dates, as Arduino's
ESP-IDF is built without that. On a real board it has read a page, and refused servers with an expired or a self-signed certificate.

## On the board

- Ruby runs on one task with a 32 KB stack. Spinel refuses `Thread`, `Mutex` and `Queue` there.
- Ruby's memory is in the PSRAM. The internal memory is left to Wi-Fi, TLS and tasks, which can use no other.
- `Integer` is 32 bits before it becomes a Bignum.
- When the program ends, the firmware prints the exit status and the heap and collector figures, and stays idle.
- The emulator has 8 MB of PSRAM too. Its clock follows the computer's: don't read pause times from it.

## Test

```sh
ruby tool_test/all.rb                    # the command, no compiler needed
bin/verify                               # the library, on CRuby and Spinel
spin-esp32 qemu examples/churn.rb        # 10,000 rounds of allocation, and the heap stays level
spin-esp32 qemu examples/store.rb        # values that survive two restarts
spin-esp32 qemu examples/https.rb        # a page from the internet, and servers that are refused
```

MIT licensed.
