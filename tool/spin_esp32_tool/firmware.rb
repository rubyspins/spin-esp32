# frozen_string_literal: true

require "fileutils"
require_relative "runtime"
require_relative "shell"

module SpinEsp32Tool
  # One Ruby program as firmware: Ruby to C with Spinel, then an Arduino sketch that calls it.
  class Firmware
    ROOT = File.expand_path("../..", __dir__)
    LIBRARY = File.join(ROOT, "lib")
    # The emulator does not start from QIO flash.
    PROFILES = {
      board: { menu: "PSRAM=opi", memory: "qio_opi", without: "emulator/wifi.c" },
      qemu: { menu: "PSRAM=opi,FlashMode=dio", memory: "dio_opi", without: "wifi.c" },
    }.freeze
    # How the core divides a flash of so many megabytes. From 8 MB on there are two places for a program, for updates over the air.
    FLASH = {
      4 => { partitions: "huge_app", bytes: 0x300000 },
      8 => { partitions: "default_8MB", bytes: 0x330000 },
      16 => { partitions: "default_16MB", bytes: 0x640000 },
    }.freeze
    # `exit` would restart the board. The collector is wrapped to time its pauses, poll to answer for the console, and
    # malloc to put what is Ruby's into the PSRAM.
    LINK_FLAGS = "-u __wrap_longjmp -Wl,--wrap=exit -Wl,--wrap=sp_gc_collect -Wl,--wrap=poll " \
                 "-Wl,--wrap=malloc -Wl,--wrap=calloc -Wl,--wrap=realloc"

    attr_reader :directory

    def initialize(toolchain, program, profile:, flash: 4, build: File.expand_path("build/esp32"), options: [])
      @toolchain = toolchain
      @program = File.expand_path(program)
      raise Error, "No such program: #{program}" unless File.file?(@program)

      @profile = PROFILES.fetch(profile)
      @flash = flash
      @cache = build
      @options = ["-I", LIBRARY, *options]
      @name = File.basename(program, ".rb").gsub(/[^A-Za-z0-9_]/, "_")
      @directory = File.join(build, profile.to_s, @name)
    end

    def fqbn = "esp32:esp32:#{Toolchain::CHIP}:FlashSize=#{@flash}M,#{@profile[:menu]}"
    def sketch = File.join(@directory, @name)
    def output = File.join(@directory, "out")
    def image = File.join(output, "#{@name}.ino.merged.bin")
    def elf = File.join(output, "#{@name}.ino.elf")

    # Builds the firmware and answers what arduino-cli says of its size.
    def build
      lines = @toolchain.build_lines(@program, @options)
      flags = @toolchain.compile_flags(lines, memory: @profile[:memory])
      prepare
      program = compile_program(flags)
      archives = Runtime.new(@toolchain, flags, cache: @cache).archives
      link([program, *compile_board(flags), *board_objects(lines, flags), *archives])
    end

    private

    def prepare
      FileUtils.mkdir_p([sketch, output])
      FileUtils.cp(File.join(ROOT, "board/sketch.ino"), File.join(sketch, "#{@name}.ino"))
    end

    def compile_program(flags)
      source = File.join(@directory, "program.c")
      Shell.run(@toolchain.spinel, "--cc=#{@toolchain.gcc}", *@options, @program, "-c", "--no-line-map", "-o", source)
      compile(source, [*flags, "-Dmain=spin_esp32_program"])
    end

    # The emulator has another kind of network.
    def compile_board(flags)
      sources = Dir["**/*.c", base: File.join(ROOT, "board")].sort - [@profile[:without]]
      sources.map { |source| compile(File.join(ROOT, "board", source), flags) }
    end

    # Spinel ships the C of a package such as json with an object for this machine. That one is compiled again.
    # What the program links with --link is for the board already.
    def board_objects(lines, flags)
      lines.objects.map do |object|
        source = object.sub(/\.o\z/, ".c")
        source != object && File.file?(source) ? compile(source, flags) : object
      end
    end

    def compile(source, flags)
      object = File.join(@directory, "#{File.basename(source, ".c")}.o")
      Shell.run(@toolchain.gcc, *flags, "-c", source, "-o", object)
      object
    end

    # The core's menu has no 16 MB flash with more than 3 MB for a program, so its table is named here.
    def link(files)
      Shell.run("arduino-cli", "compile", "--fqbn", fqbn, "--output-dir", output,
                "--build-property", "build.partitions=#{FLASH.fetch(@flash)[:partitions]}",
                "--build-property", "upload.maximum_size=#{FLASH.fetch(@flash)[:bytes]}",
                "--build-property", "build.extra_libs=#{files.map { |file| %("#{file}") }.join(" ")}",
                "--build-property", "compiler.c.elf.extra_flags=#{LINK_FLAGS}", sketch)
    end
  end
end
