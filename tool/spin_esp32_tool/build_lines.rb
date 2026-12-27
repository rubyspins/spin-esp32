# frozen_string_literal: true

require_relative "error"

module SpinEsp32Tool
  # What `spinel --print-build` says a program needs to compile and link.
  class BuildLines
    attr_reader :flags, :includes, :objects

    def self.parse(text) = new(text)

    def initialize(text)
      @flags = []
      @includes = []
      @objects = []
      text.each_line(chomp: true) { |line| read(line) }
    end

    private

    def read(line)
      kind, value = line.split(" ", 2)
      case kind
      when "cflag" then @flags.concat(value.split(" ", 2))
      when "define" then @flags << value
      when "include" then @includes << value
      when "link" then @objects << value
      when "lib" then refuse(value) unless value == "-lm"
      when "source", "runtime", nil then nil
      else raise Error, "Unknown line from spinel --print-build: #{line}"
      end
    end

    def refuse(library)
      raise Error, "The program needs #{library}, which has no build for the board"
    end
  end
end
