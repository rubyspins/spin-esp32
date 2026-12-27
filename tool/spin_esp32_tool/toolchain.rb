# frozen_string_literal: true

require_relative "build_lines"
require_relative "shell"

module SpinEsp32Tool
  # Spinel, the Arduino ESP32 core and its compiler, as installed on this machine.
  class Toolchain
    CORE = "3.3.10"
    CHIP = "esp32s3"
    ARDUINO = %w[~/Library/Arduino15 ~/.arduino15].freeze # macOS, Linux

    attr_reader :spinel_root

    def initialize(spinel: ENV["SPINEL_ROOT"], arduino: ENV["ARDUINO_DATA"])
      @arduino = arduino || installed_arduino
      @spinel_root = File.expand_path(spinel || root_on_path)
      check(File.join(@spinel_root, "lib/newlib/sp_newlib.c"), "Spinel checkout: set SPINEL_ROOT")
      check(sdk, "Arduino core: arduino-cli core install esp32:esp32@#{CORE}")
    end

    def spinel = File.join(@spinel_root, "bin/spinel")
    def gcc = @gcc ||= tool("gcc")
    def ar = @ar ||= tool("ar")
    def size = @size ||= tool("size")
    def sdk = File.join(@arduino, "packages/esp32/tools/#{CHIP}-libs/#{CORE}")
    def version = @version ||= Shell.run(spinel, "--version").strip

    def esptool
      found = Dir[File.join(@arduino, "packages/esp32/tools/esptool_py/*/esptool")].max
      found || raise(Error, "No esptool in the Arduino core")
    end

    def build_lines(program, options)
      BuildLines.parse(Shell.read(spinel, "--cc=#{gcc}", *options, program, "--print-build"))
    end

    # The flags of the Arduino core. Spinel's own headers go in front of the SDK's.
    def compile_flags(lines, memory:)
      ["@#{sdk}/flags/c_flags", "-Os", "-w", *lines.flags,
       "-DSP_HAVE_GETENTROPY",
       "-I#{@spinel_root}/lib/regexp/shim",
       *lines.includes.map { |dir| "-I#{dir}" },
       "@#{sdk}/flags/defines", "-iprefix", "#{sdk}/include/", "@#{sdk}/flags/includes",
       "-I#{sdk}/#{memory}/include"]
    end

    private

    def installed_arduino
      directories = ARDUINO.map { |path| File.expand_path(path) }
      directories.find { |path| File.directory?(path) } || directories.first
    end

    def root_on_path
      directory = ENV.fetch("PATH", "").split(File::PATH_SEPARATOR).find { |dir| File.executable?(File.join(dir, "spinel")) }
      raise Error, "No spinel on PATH: set SPINEL_ROOT" unless directory

      File.expand_path("../..", File.realpath(File.join(directory, "spinel")))
    end

    def tool(name)
      pattern = File.join(@arduino, "packages/esp32/tools/esp-x32/*/bin/xtensa-#{CHIP}-elf-#{name}")
      Dir[pattern].max || raise(Error, "No #{File.basename(pattern)} in the Arduino core")
    end

    def check(path, hint)
      raise Error, "Missing #{hint} (looked at #{path})" unless File.exist?(path)
    end
  end
end
