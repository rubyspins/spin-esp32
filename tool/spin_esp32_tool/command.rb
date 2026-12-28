# frozen_string_literal: true

require "optparse"
require_relative "firmware"
require_relative "qemu"
require_relative "toolchain"

module SpinEsp32Tool
  # The command `spin-esp32`.
  class Command
    USAGE = <<~TEXT
      Usage: spin-esp32 COMMAND [options] program.rb [-- spinel options]

        build    compile the program for the board
        flash    build, and write it to the board
        qemu     build, and run it in the emulator
        monitor  show the board's console
    TEXT
    COMMANDS = %w[build flash qemu monitor].freeze
    BAUD = 115_200
    SPEEDS = [115_200, 230_400, 460_800, 921_600].freeze # those of the core

    def initialize(out: $stdout, err: $stderr)
      @out = out
      @err = err
      @timeout = 60
      @flash = 4
      @speed = SPEEDS.last
    end

    # Answers the exit status.
    def run(arguments)
      arguments, @spinel_options = split(arguments)
      parser.parse!(arguments)
      name, program = arguments
      return usage unless COMMANDS.include?(name) && (program || name == "monitor")

      name == "monitor" ? monitor : public_send(name, program)
    rescue Error, OptionParser::ParseError => e
      @err.puts "spin-esp32: #{e.message}"
      1
    end

    def build(program)
      report(firmware(program, :board))
      0
    end

    def flash(program)
      target = firmware(program, :board)
      report(target)
      @err.puts Shell.run("arduino-cli", "upload", "--fqbn", "#{target.fqbn},UploadSpeed=#{@speed}", "-p", port, "--input-dir", target.output)
      0
    end

    def qemu(program)
      target = firmware(program, :qemu)
      report(target)
      session = Qemu.new.run(target.image, timeout: @timeout) { |line| @out.puts line }
      @err.puts session.stats.map { |key, value| "#{key}=#{value}" }.join(" ")
      session.status
    end

    private

    def split(arguments)
      index = arguments.index("--") || arguments.length
      [arguments.take(index), arguments.drop(index + 1)]
    end

    def parser
      OptionParser.new(USAGE) do |options|
        options.on("-p", "--port PORT", "the board's serial port") { |value| @port = value }
        options.on("-f", "--flash-size MB", Integer, Firmware::FLASH.keys, "the board's flash: #{Firmware::FLASH.keys.join(", ")} (#{@flash})") { |value| @flash = value }
        options.on("-s", "--speed BAUD", Integer, SPEEDS, "how fast to flash: #{SPEEDS.join(", ")} (#{@speed})") { |value| @speed = value }
        options.on("-t", "--timeout SECONDS", Integer, "how long the emulator may run (#{@timeout})") { |value| @timeout = value }
      end
    end

    def usage
      @err.puts parser.help
      2
    end

    def firmware(program, profile)
      Firmware.new(Toolchain.new, program, profile: profile, flash: @flash, options: @spinel_options)
    end

    def report(target) = @err.puts(target.build.lines.grep(/\A(Sketch|Global variables) use/))

    def port
      @port ||= Dir["/dev/cu.{usbserial,wchusbserial,usbmodem}*"].first || raise(Error, "No board found: connect it, or use --port")
    end

    def monitor = system("arduino-cli", "monitor", "-p", port, "-c", "baudrate=#{BAUD}") ? 0 : 1
  end
end
