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
      board: { menu: "PSRAM=opi", memory: "qio_opi" },
      qemu: { menu: "PSRAM=opi,FlashMode=dio", memory: "dio_opi" },
    }.freeze
    # `exit` would restart the board. The collector is wrapped to time its pauses, and poll to answer for the console.
    LINK_FLAGS = "-u __wrap_longjmp -Wl,--wrap=exit -Wl,--wrap=sp_gc_collect -Wl,--wrap=poll"

    attr_reader :directory

    def initialize(toolchain, program, profile:, build: File.expand_path("build/esp32"), options: [])
      @toolchain = toolchain
      @program = File.expand_path(program)
      raise Error, "No such program: #{program}" unless File.file?(@program)

      @profile = PROFILES.fetch(profile)
      @cache = build
      @options = ["-I", LIBRARY, *options]
      @name = File.basename(program, ".rb").gsub(/[^A-Za-z0-9_]/, "_")
      @directory = File.join(build, profile.to_s, @name)
    end

    def fqbn = "esp32:esp32:#{Toolchain::CHIP}:PartitionScheme=huge_app,#{@profile[:menu]}"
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
      link([program, compile_board(flags), *board_objects(lines, flags), *archives])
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

    def compile_board(flags) = compile(File.join(ROOT, "board/board.c"), flags)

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

    def link(files)
      Shell.run("arduino-cli", "compile", "--fqbn", fqbn, "--output-dir", output,
                "--build-property", "build.extra_libs=#{files.map { |file| %("#{file}") }.join(" ")}",
                "--build-property", "compiler.c.elf.extra_flags=#{LINK_FLAGS}", sketch)
    end
  end
end
