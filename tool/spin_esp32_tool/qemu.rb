# frozen_string_literal: true

require "timeout"
require_relative "session"

module SpinEsp32Tool
  # Runs a firmware image in Espressif's QEMU, which has an ESP32-S3; the usual QEMU has none.
  class Qemu
    FLASH_BYTES = 16 * 1024 * 1024 # the emulated flash is only found at this size
    PSRAM = %w[-m 8M -global driver=ssi_psram,property=is_octal,value=true].freeze # OPI, as on the board
    NETWORK = %w[-nic user,model=open_eth].freeze # as board/emulator/wifi.c expects it

    def initialize(binary: ENV["SPIN_ESP32_QEMU"])
      @binary = binary || "qemu-system-xtensa"
    end

    def run(image, timeout:, &echo)
      session = Session.new(&echo)
      IO.popen(command(pad(image)), err: %i[child out]) do |console|
        Timeout.timeout(timeout, Error, "No end after #{timeout} s in QEMU") { follow(console, session) }
      ensure
        Process.kill(:KILL, console.pid)
      end
      session
    rescue Errno::ENOENT
      raise Error, "No #{@binary}: set SPIN_ESP32_QEMU to the one from github.com/espressif/qemu/releases"
    end

    private

    def follow(console, session)
      until session.finished?
        line = console.gets || raise(Error, "QEMU ended before the program did")
        session.read(line)
      end
    end

    def command(flash)
      [@binary, "-nographic", "-machine", "esp32s3", *PSRAM, *NETWORK, "-drive", "file=#{flash},if=mtd,format=raw"]
    end

    def pad(image)
      data = File.binread(image)
      raise Error, "The image is over 16 MB" if data.bytesize > FLASH_BYTES

      "#{image}.16m".tap { |path| File.binwrite(path, data.ljust(FLASH_BYTES, "\xFF".b)) }
    end
  end
end
