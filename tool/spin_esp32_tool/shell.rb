# frozen_string_literal: true

require "open3"
require_relative "error"

module SpinEsp32Tool
  # Runs commands, and raises with their output when one fails.
  module Shell
    module_function

    def run(*command, chdir: Dir.pwd)
      output, status = Open3.capture2e(*command, chdir: chdir)
      return output if status.success?

      raise Error, "#{command.first(4).join(" ")} ... failed:\n#{output.lines.last(40).join}"
    end

    # Like run, but answers only the standard output: warnings are not a part of it.
    def read(*command)
      output, errors, status = Open3.capture3(*command)
      return output if status.success?

      raise Error, "#{command.first(4).join(" ")} ... failed:\n#{(output + errors).lines.last(40).join}"
    end

    # Runs the block for each item, a few at a time.
    def parallel(items, workers: 6)
      queue = Queue.new
      items.each { |item| queue << item }
      queue.close
      threads = Array.new(workers) do
        Thread.new do
          Thread.current.report_on_exception = false
          while (item = queue.pop)
            yield item
          end
        end
      end
      threads.each(&:join)
    end
  end
end
