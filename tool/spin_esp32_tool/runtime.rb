# frozen_string_literal: true

require "digest"
require "fileutils"
require_relative "shell"

module SpinEsp32Tool
  # Spinel's runtime compiled for the board, kept until its sources or flags change.
  class Runtime
    def initialize(toolchain, flags, cache:)
      @toolchain = toolchain
      @flags = flags
      @cache = cache
    end

    # The archives in link order: what the board leaves out comes last.
    def archives
      [build("libspinel.a", runtime_sources), build("libspinel_newlib.a", [source("newlib/sp_newlib.c")])]
    end

    private

    def source(path) = File.join(@toolchain.spinel_root, "lib", path)
    def runtime_sources = Dir[source("*.c")].sort + Dir[source("regexp/*.c")].sort

    def directory = @directory ||= File.join(@cache, "runtime-#{digest}")

    def digest
      files = Dir[source("**/*.{c,h,inc}")].sort
      sum = Digest::SHA256.new
      [@toolchain.gcc, *@flags].each { |part| sum << part << "\0" }
      files.each { |file| sum << file << File.binread(file) }
      sum.hexdigest[0, 16]
    end

    def build(name, sources)
      archive = File.join(directory, name)
      return archive if File.exist?(archive)

      objects = sources.to_h { |file| [file, File.join(directory, name, "#{object_name(file)}.o").sub(".a/", "/")] }
      FileUtils.mkdir_p(File.dirname(objects.values.first))
      Shell.parallel(sources) { |file| Shell.run(@toolchain.gcc, *@flags, "-c", file, "-o", objects.fetch(file)) }
      Shell.run(@toolchain.ar, "rcs", "#{archive}.new", *objects.values)
      File.rename("#{archive}.new", archive)
      archive
    end

    def object_name(file) = file.delete_prefix(source("")).tr("/", "_").delete_suffix(".c")
  end
end
