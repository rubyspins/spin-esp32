# spin-esp32

Ruby programs as firmware for the ESP32-S3. [Spinel](https://github.com/matz/spinel) compiles the Ruby to C, and the
Arduino ESP32 core turns it into an image. There is no interpreter on the board.

**Early work.** The examples run in Espressif's emulator. Nothing has run on a real board yet, and there is no API for pins,
I2C, displays or Wi-Fi.

## Set up

- Ruby 3.2 or later, and `gem install spin-esp32`.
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

## On the board

- Ruby runs on one task with a 32 KB stack. Spinel refuses `Thread`, `Mutex` and `Queue` there.
- `Integer` is 32 bits before it becomes a Bignum.
- When the program ends, the firmware prints the exit status and the heap and collector figures, and stays idle.
- The emulator has 8 MB of PSRAM too. Its clock follows the computer's: don't read pause times from it.

## Test

```sh
ruby tool_test/all.rb                    # the command, no compiler needed
bin/verify                               # the library, on CRuby and Spinel
spin-esp32 qemu examples/churn.rb        # 10,000 rounds of allocation, and the heap stays level
```

MIT licensed.
