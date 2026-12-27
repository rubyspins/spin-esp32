# frozen_string_literal: true

require "rbconfig"
require_relative "helper"
require "spin_esp32_tool/shell"

class ShellTest < Minitest::Test
  def test_reads_the_output_without_the_warnings
    assert_equal "link a.o\n", ruby('warn "warning: slow"; puts "link a.o"')
  end

  def test_shows_the_errors_of_a_command_that_fails
    error = assert_raises(SpinEsp32Tool::Error) { ruby('warn "no such file"; exit 1') }
    assert_match(/no such file/, error.message)
  end

  private

  def ruby(code) = SpinEsp32Tool::Shell.read(RbConfig.ruby, "-e", code)
end
