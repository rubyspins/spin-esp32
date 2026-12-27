# frozen_string_literal: true

require_relative "error"

module SpinEsp32Tool
  # Reads a board's console: what the Ruby program printed, between the firmware's own marks.
  class Session
    START = "[spin-esp32] start"
    RESTART = "[spin-esp32] restart"
    FINISH = /\A\[spin-esp32\] exit=(\d+) (.*)\z/
    CRASH = /Guru Meditation Error|Stack canary watchpoint|stack overflow in task|abort\(\) was called|assert failed:/

    attr_reader :output, :status, :stats

    def initialize(&echo)
      @echo = echo
      @output = []
      @stats = {}
      @started = false
    end

    def finished? = !@status.nil?

    def read(raw)
      line = raw.scrub.chomp.delete_suffix("\r")
      raise Error, "The board crashed: #{line}" if CRASH.match?(line)
      return @started = true if line == START
      return @started = false if line == RESTART
      return unless @started
      return finish(Regexp.last_match) if FINISH.match(line)

      @output << line
      @echo&.call(line)
    end

    private

    def finish(match)
      @status = match[1].to_i
      @stats = match[2].split.to_h { |pair| pair.split("=") }.transform_values(&:to_i)
    end
  end
end
