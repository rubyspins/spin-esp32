# frozen_string_literal: true

started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
sleep 0.2
waited = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
puts waited.between?(0.19, 5) ? "slept" : "slept #{waited} s"
