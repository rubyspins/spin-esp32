# frozen_string_literal: true

require_relative "helper"
require "stringio"
require "spin_esp32_tool/command"

class CommandTest < Minitest::Test
  def run_command(*arguments)
    err = StringIO.new
    [SpinEsp32Tool::Command.new(out: StringIO.new, err: err).run(arguments), err.string]
  end

  def test_shows_its_usage_without_a_command_or_program
    [[], ["qemu"], ["polish", "app.rb"]].each do |arguments|
      status, text = run_command(*arguments)
      assert_equal 2, status
      assert_match(/Usage: spin-esp32/, text)
    end
  end

  def test_reports_an_unknown_option
    status, text = run_command("build", "--fast", "app.rb")
    assert_equal 1, status
    assert_match(/--fast/, text)
  end
end
