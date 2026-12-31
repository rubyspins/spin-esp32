# Changelog

## Unreleased

- Needs Ruby 3.4 or later. Ruby 3.2 has reached the end of its life, and 3.3 does in March 2027.

## 0.2.2 (2026-12-31)

- The gem's files have no `# frozen_string_literal: true`: run Ruby with `--enable-frozen-string-literal` to freeze string literals, as Spinel does.

## 0.2.1 (2026-12-28)

- HTTPS is checked on a real board, not only in the emulator.
- The code is formatted with [spin-lint](https://github.com/rubyspins/spin-lint). The gem's behavior does not change.

## 0.2.0 (2026-12-28)

- `SpinEsp32::Store` keeps texts and numbers when the board is switched off, and `SpinEsp32.restart` starts the program again
- `SpinEsp32::Wifi` finds networks and joins one, without waiting
- `SpinEsp32::Http` asks servers over HTTPS or HTTP, without waiting. A real page has been read in the emulator only
- The emulator has a network called `Emulator`, with this computer and the internet behind it
- Ruby's memory is in the PSRAM. Small objects filled the internal memory before, and left none for Wi-Fi, TLS and tasks
- `spin-esp32 qemu` passes each line on as it comes, also into a pipe
- `--flash-size` for boards with 8 or 16 MB of flash: a program may take 6.25 MB on the largest
- The emulator has 8 MB of PSRAM, like the board, so programs with large buffers run there
- `--speed` for cables that do not manage 921600 baud
- `--link` takes an archive for the ESP32-S3; it was compiled as C before

## 0.1.1 (2026-12-27)

- Works with current Spinel from [rubyspins/spinel](https://github.com/rubyspins/spinel), from commit `57bee475a0` on, as well as with the release `2026.12.22.1`

## 0.1.0 (2026-12-27)

First version. The examples run in the emulator; no real board has been tried yet.

- `spin-esp32 build`, `flash`, `qemu` and `monitor` for the ESP32-S3, with the packages of Spinel that have C code, such as `json`
- `SpinEsp32.free_heap`, `.collections` and `.longest_collection_us`
- `sleep` and `warn` work, and an allocation that fails is reported with its size
- The collector runs earlier when little memory is free, so that ESP-IDF keeps some for itself
- The examples `hello.rb`, `churn.rb`, `json.rb`, `sleep.rb` and `errors.rb`
