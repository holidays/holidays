require File.expand_path(File.dirname(__FILE__)) + '/../test_helper'
require 'json'
require 'open3'
require 'rbconfig'

class CustomBuiltinRegionTest < Test::Unit::TestCase
  LIB_PATH = File.expand_path(File.dirname(__FILE__) + '/../../lib')
  DEFS_PATH = File.expand_path(File.dirname(__FILE__) + '/data/test_builtin_region_custom_defs.yaml')

  # The bug only shows when load_custom runs before the built-in region was
  # ever queried. Within this suite test/defs loads every region first, so
  # the scenario runs in a fresh Ruby process to start from a clean state.
  SCRIPT = <<~RUBY
    require 'holidays'
    require 'json'

    Holidays.load_custom(ARGV[0])

    result = [:gb, :gb_eng].to_h do |region|
      holidays = Holidays.between(Date.civil(2019, 12, 24), Date.civil(2020, 1, 1), region, :observed)
      [region, holidays.map { |h| [h[:date].to_s, h[:name]] }]
    end

    puts JSON.generate(result)
  RUBY

  def setup
    @expected = [
      ["2019-12-25", "Christmas Day"],
      ["2019-12-26", "Boxing Day"],
      ["2019-12-27", "Zzz Custom GB Day"],
      ["2020-01-01", "New Year's Day"],
    ]
  end

  def test_built_in_holidays_survive_load_custom_for_a_built_in_region
    out, err, status = Open3.capture3(RbConfig.ruby, "-I#{LIB_PATH}", '-e', SCRIPT, DEFS_PATH)
    assert status.success?, err

    result = JSON.parse(out)

    assert_equal @expected, result['gb'].sort
    assert_equal @expected, result['gb_eng'].sort
  end
end
