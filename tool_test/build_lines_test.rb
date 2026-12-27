# frozen_string_literal: true

require_relative "helper"
require "spin_esp32_tool/build_lines"

class BuildLinesTest < Minitest::Test
  def parse(text) = SpinEsp32Tool::BuildLines.parse(text)

  def test_reads_flags_includes_and_objects
    lines = parse(<<~TEXT)
      cflag -ffp-contract=off
      cflag -include /spinel/sp_newlib_config.h
      define -D_TIME_BITS=64
      include /spinel/lib
      link /cache/native.o
      source /tmp/out.c
      runtime /spinel/lib/libspinel_rt.a
      lib -lm
    TEXT

    assert_equal ["-ffp-contract=off", "-include", "/spinel/sp_newlib_config.h", "-D_TIME_BITS=64"], lines.flags
    assert_equal ["/spinel/lib"], lines.includes
    assert_equal ["/cache/native.o"], lines.objects
  end

  def test_refuses_a_library_the_board_lacks
    error = assert_raises(SpinEsp32Tool::Error) { parse("lib -lsqlite3\n") }
    assert_match(/-lsqlite3/, error.message)
  end

  def test_refuses_a_line_it_does_not_know
    assert_raises(SpinEsp32Tool::Error) { parse("framework Cocoa\n") }
  end
end
