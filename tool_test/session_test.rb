# frozen_string_literal: true

require_relative "helper"
require "spin_esp32_tool/session"

class SessionTest < Minitest::Test
  def session(*lines)
    SpinEsp32Tool::Session.new.tap { |session| lines.each { |line| session.read("#{line}\r\n") } }
  end

  def test_keeps_only_what_the_program_printed
    result = session("ESP-ROM:esp32s3", "[spin-esp32] start", "hello", "", "[spin-esp32] exit=3 collections=12 longest_us=450")

    assert_equal ["hello", ""], result.output
    assert_equal 3, result.status
    assert_equal({ "collections" => 12, "longest_us" => 450 }, result.stats)
  end

  def test_goes_on_after_a_restart
    result = session("[spin-esp32] start", "one", "[spin-esp32] restart", "ESP-ROM:esp32s3", "[spin-esp32] start", "two")

    assert_equal %w[one two], result.output
  end

  def test_is_not_finished_while_the_program_runs
    refute_predicate session("[spin-esp32] start", "hello"), :finished?
  end

  def test_a_crash_is_an_error_even_before_the_start
    ["Guru Meditation Error: Core  1 panic'ed", "abort() was called at PC 0x42"].each do |line|
      assert_raises(SpinEsp32Tool::Error) { session(line) }
    end
  end

  def test_survives_bytes_that_are_not_text
    assert_equal ["\uFFFD"], session("[spin-esp32] start", "\xFF").output
  end
end
