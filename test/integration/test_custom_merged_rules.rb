require File.expand_path(File.dirname(__FILE__)) + '/../test_helper'

class CustomMergedRulesTest < Test::Unit::TestCase
  def setup
    Holidays.load_custom('test/data/test_merged_regions_defs.yaml')
    @date = Date.civil(2026, 12, 26)
  end

  def test_every_region_of_merged_rules_gets_the_holiday
    [:custom_merge_a, :custom_merge_b, :custom_merge_c].each do |region|
      assert_equal ['Merged Day'], Holidays.on(@date, region).map { |h| h[:name] }, region.to_s
    end
  end
end
