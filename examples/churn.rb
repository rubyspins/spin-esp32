# frozen_string_literal: true

# Allocates for a long time beside a history it keeps, and checks that the free heap stays level.

require "spin_esp32"

Result = Struct.new(:round, :winner, :points)

class Refused < StandardError; end

ROUNDS = 10_000
HISTORY = 200
SLACK = 4_096

def play(round)
  raise Refused, "round #{round}" if (round % 97).zero?

  label = "round #{round}: " + %w[east south west north].fetch(round % 4)
  Result.new(round, label.split(": ").last, [round % 7, round % 5, round % 3].sum * 100)
end

def free_after_collecting
  GC.start
  SpinEsp32.free_heap
end

history = []
refused = 0
points = 0
level = 0

ROUNDS.times do |round|
  begin
    result = play(round)
    points += result.points
    history << result
    history.shift if history.length > HISTORY
  rescue Refused
    refused += 1
  end
  level = free_after_collecting if round == 1_000
end

lost = level - free_after_collecting
puts "rounds=#{ROUNDS} refused=#{refused} points=#{points} last=#{history.last.winner}"
puts lost > SLACK ? "heap shrank by #{lost} bytes" : "heap level"
exit 1 if lost > SLACK
