require File.expand_path(File.dirname(__FILE__)) + '/../../../test_helper'

require 'holidays/finder/context/search'

class FinderSearchTests < Test::Unit::TestCase
  def setup
    @holidays_by_month_repo = mock()
    @custom_method_processor = mock()
    @day_of_month_calculator = mock()

    @in_region_rule = mock()
    @year_range_rule = mock()
    @rules = {:in_region => @in_region_rule, :year_range => @year_range_rule}

    @custom_method_repo = mock()
    @proc_cache_repo = mock()

    @start_date = Date.civil(2015, 1, 1)
    @end_date = Date.civil(2015, 1, 1)
    @dates_driver = {2015 => [1]}
    @regions = [:us]
    @options = []

    @holidays_by_month_repo.expects(:all).at_most_once.returns({1 => [:mday => 1, :name => "Test", :regions=>@regions]})
    @in_region_rule.expects(:call).at_most_once.returns(true)
    @year_range_rule.expects(:call).at_most_once.returns(false)

    @subject = Holidays::Finder::Context::Search.new(
      @holidays_by_month_repo,
      @custom_method_processor,
      @day_of_month_calculator,
      @rules,
    )
  end

  def test_raises_error_if_dates_driver_is_empty
    @dates_driver = {}
    assert_raises ArgumentError do
      @subject.call(@dates_driver, @regions, @options)
    end
  end

  def test_raises_error_if_dates_driver_contains_bad_month
    @dates_driver = {2015 => [100]}
    assert_raises ArgumentError do
      @subject.call(@dates_driver, @regions, @options)
    end
  end

  def test_raises_error_if_dates_driver_contains_bad_month_mixed_with_valid_months
    @dates_driver = {2015 => [1, 12], 2020 => [1, 200]}
    assert_raises ArgumentError do
      @subject.call(@dates_driver, @regions, @options)
    end
  end

  def test_returns_nothing_if_holidays_repo_is_empty
    @holidays_by_month_repo.expects(:all).returns({})
    assert_equal([], @subject.call(@dates_driver, @regions, @options))
  end

  def test_returns_nothing_if_holidays_repo_month_is_empty
    @holidays_by_month_repo.expects(:all).returns({1 => []})
    assert_equal([], @subject.call(@dates_driver, @regions, @options))
  end

  def test_returns_nothing_if_holidays_not_in_region
    @holidays_by_month_repo.expects(:all).returns({1 => [:regions=>[:other_region]]})
    @in_region_rule.expects(:call).with(@regions, [:other_region], nil).returns(false)
    assert_equal([], @subject.call(@dates_driver, @regions, @options))
  end

  def test_passes_excluded_regions_to_in_region_rule
    @holidays_by_month_repo.expects(:all).returns({1 => [:mday => 1, :name => "Test", :regions => [:us], :excluded_regions => [:us_hi]]})
    @in_region_rule.expects(:call).with([:us_hi], [:us], [:us_hi]).returns(false)
    assert_equal([], @subject.call(@dates_driver, [:us_hi], @options))
  end

  def test_returns_nothing_if_only_informal_holidays_are_returned_and_no_informal_flag_set
    @holidays_by_month_repo.expects(:all).returns({1 => [:type => :informal, :regions=>@regions]})
    assert_equal([], @subject.call(@dates_driver, @regions, @options))
  end

  def test_year_rule_set_but_not_in_required_years_returns_nothing
    @holidays_by_month_repo.expects(:all).at_most_once.returns({1 => [:mday => 1, :name => "Test", :regions=>@regions, :year_ranges => [:after => 2000]]})
    assert_equal([], @subject.call(@dates_driver, @regions, @options))
  end

  def test_function_present_returns_date
    @holidays_by_month_repo.expects(:all).at_most_once.returns({1 => [:mday => 1, :name => "Test", :regions=> @regions, :function => "func-id", :function_arguments => [:year], :function_modifier => 1]})

    returned_date = Date.civil(2015, 3, 10)
    @custom_method_processor.expects(:call).with(
      {:year => 2015, :month => 1, :day => 1, :region => :us},
      "func-id",
      [:year],
      1,
    ).returns(returned_date)

    assert_equal(
      [{
        :date => Date.civil(2015, 3, 10),
        :name => "Test",
        :regions => [:us],
      }],
       @subject.call(@dates_driver, @regions, @options)
    )
  end

  #FIXME This is a test that reflects how the current system works
  #      but this is NOT valid. See https://github.com/holidays/holidays/issues/204
  def test_function_returns_nil_date_should_not_be_returned
    @holidays_by_month_repo.expects(:all).at_most_once.returns({1 => [:mday => 1, :name => "Test", :regions=> @regions, :function => "func-id", :function_arguments => [:year], :function_modifier => 1]})

    @custom_method_processor.expects(:call).with(
      {:year => 2015, :month => 1, :day => 1, :region => :us},
      "func-id",
      [:year],
      1,
    ).returns(nil)

    assert_equal([], @subject.call(@dates_driver, @regions, @options))
  end

  def test_function_not_present_mday_set
    @holidays_by_month_repo.expects(:all).at_most_once.returns({1 => [:mday => 15, :name => "Test", :regions=> @regions]})

    assert_equal(
      [{
        :date => Date.civil(2015, 1, 15),
        :name => "Test",
        :regions => [:us],
      }],
       @subject.call(@dates_driver, @regions, @options)
    )
  end

  def test_function_not_present_mday_not_set
    @holidays_by_month_repo.expects(:all).at_most_once.returns({1 => [:name => "Test", :week => 1, :wday => 1, :regions=> @regions]})

    @day_of_month_calculator.expects(:call).with(2015, 1, 1, 1).returns(20)

    assert_equal(
      [{
        :date => Date.civil(2015, 1, 20),
        :name => "Test",
        :regions => [:us],
      }],
      @subject.call(@dates_driver, @regions, @options)
    )
  end

  def test_returns_holiday_if_informal_and_informal_flag_set
    @holidays_by_month_repo.expects(:all).at_most_once.returns({1 => [:mday => 13, :name => "Test", :type => :informal, :regions=>@regions]})

    assert_equal(
      [{
        :date => Date.civil(2015, 1, 13),
        :name => "Test",
        :regions => [:us],
      }],
      @subject.call(@dates_driver, @regions, [:informal])
    )
  end

  def test_does_not_return_holiday_if_informal_and_informal_flag_not_set
    @holidays_by_month_repo.expects(:all).at_most_once.returns({1 => [:mday => 13, :name => "Test", :type => :informal, :regions=>@regions]})

    assert_equal([], @subject.call(@dates_driver, @regions, @options))
  end

  def test_returns_observed_result_if_observed_set_and_observed_function_present
    @holidays_by_month_repo.expects(:all).at_most_once.returns({1 => [:mday => 8, :name => "Test", :type => :observed, :observed => "SOME_OBSERVED_FUNC_ID", :regions=>@regions]})

    @custom_method_processor.expects(:call).with(
      {:year => 2015, :month => 1, :day => 8, :region => :us},
      "SOME_OBSERVED_FUNC_ID",
      [:date],
    ).returns(Date.civil(2015, 10, 1))

    assert_equal(
      [{
        :date => Date.civil(2015, 10, 1),
        :name => "Test",
        :regions => [:us],
      }],
      @subject.call(@dates_driver, @regions, [:observed])
    )
  end

  def test_passes_declared_observed_arguments_to_the_observed_function
    @holidays_by_month_repo.expects(:all).at_most_once.returns({1 => [:mday => 8, :name => "Test", :type => :observed, :observed => "SOME_OBSERVED_FUNC_ID", :observed_arguments => [:date, :region], :regions=>@regions]})

    @custom_method_processor.expects(:call).with(
      {:year => 2015, :month => 1, :day => 8, :region => :us},
      "SOME_OBSERVED_FUNC_ID",
      [:date, :region],
    ).returns(Date.civil(2015, 10, 1))

    assert_equal(
      [{
        :date => Date.civil(2015, 10, 1),
        :name => "Test",
        :regions => [:us],
      }],
      @subject.call(@dates_driver, @regions, [:observed])
    )
  end

  def test_returns_unobserved_date_if_observed_method_not_set_but_flag_is_present
    @holidays_by_month_repo.expects(:all).at_most_once.returns({1 => [:mday => 14, :name => "Test", :type => :observed, :observed => "SOME_OBSERVED_FUNC_ID", :regions=>@regions]})

    assert_equal(
      [{
        :date => Date.civil(2015, 1, 14),
        :name => "Test",
        :regions => [:us],
      }],
      @subject.call(@dates_driver, @regions, @options)
    )
  end

  # This is a specific scenario but it COULD happen in our current flow. The goal: any date
  # manipulation that occurs for a specific holiday should have no impact on other holidays.
  def test_returns_expected_result_if_custom_method_modifies_month_when_multiple_holidays_found
    @in_region_rule.expects(:call).twice.returns(true)
    @holidays_by_month_repo.expects(:all).at_most_once.returns(1 =>
      [
        {:mday => 14, :name => "Test", :function => "func-id", :function_arguments => [:year], :regions => @regions},
        {:mday => 14, :name => "Test2", :regions => @regions},
      ]
    )

    @custom_method_processor.expects(:call).with(
      {:year => 2015, :month => 1, :day => 14, :region => :us},
      "func-id",
      [:year],
      nil,
    ).returns(Date.civil(2015, 3, 14))

    assert_equal(
      [
        {
          :date => Date.civil(2015, 3, 14),
          :name => "Test",
          :regions => [:us],
        },
        {
          :date => Date.civil(2015, 1, 14),
          :name => "Test2",
          :regions => [:us],
        }
      ],
      @subject.call(@dates_driver, @regions, @options)
    )
  end

  def test_nil_returned_from_one_region_function_does_not_suppress_valid_result_from_other_region
    two_regions = [:r1, :r2]

    @holidays_by_month_repo.expects(:all).at_most_once.returns(1 =>
      [{ mday: 1, name: "Test", regions: two_regions, function: "func-id", function_arguments: [:year], function_modifier: nil }]
    )
    @in_region_rule.expects(:call).with(two_regions, two_regions, nil).returns(true)

    @custom_method_processor.expects(:call).with(
      { year: 2015, month: 1, day: 1, region: :r1 }, "func-id", [:year], nil,
    ).returns(nil)

    @custom_method_processor.expects(:call).with(
      { year: 2015, month: 1, day: 1, region: :r2 }, "func-id", [:year], nil,
    ).returns(Date.civil(2015, 6, 15))

    result = @subject.call(@dates_driver, two_regions, [])
    assert_equal 1, result.count
    assert_equal Date.civil(2015, 6, 15), result.first[:date]
  end

  def test_conflicting_function_in_two_regions_evaluates_each_independently
    two_regions = [:r1, :r2]

    @holidays_by_month_repo.expects(:all).at_most_once.returns(1 =>
      [{ mday: 1, name: "Test", regions: two_regions, function: "func-id", function_arguments: [:year], function_modifier: nil }]
    )
    @in_region_rule.expects(:call).with(two_regions, two_regions, nil).returns(true)

    @custom_method_processor.expects(:call).with(
      { year: 2015, month: 1, day: 1, region: :r1 }, "func-id", [:year], nil,
    ).returns(Date.civil(2015, 3, 10))

    @custom_method_processor.expects(:call).with(
      { year: 2015, month: 1, day: 1, region: :r2 }, "func-id", [:year], nil,
    ).returns(Date.civil(2015, 6, 15))

    result = @subject.call(@dates_driver, two_regions, [])
    assert_equal 2, result.count
    assert result.any? { |h| h[:date] == Date.civil(2015, 3, 10) }
    assert result.any? { |h| h[:date] == Date.civil(2015, 6, 15) }
  end

  def test_any_region_query_with_function_evaluates_function_exactly_once
    @holidays_by_month_repo.expects(:all).at_most_once.returns(1 =>
      [{ mday: 1, name: "Test", regions: [:r1], function: "func-id", function_arguments: [:year], function_modifier: nil }]
    )
    @in_region_rule.expects(:call).with([:any], [:r1], nil).returns(true)

    @custom_method_processor.expects(:call).with(
      { year: 2015, month: 1, day: 1, region: :any }, "func-id", [:year], nil,
    ).returns(Date.civil(2015, 3, 10))

    result = @subject.call(@dates_driver, [:any], [])
    assert_equal 1, result.count
    assert_equal Date.civil(2015, 3, 10), result.first[:date]
  end

  # A function (e.g. a lunar date) can land months away from the month it is
  # filed under, so it is evaluated even when its month is outside the driver.
  # See https://github.com/holidays/holidays/issues/519
  def test_function_from_month_outside_driver_is_evaluated_but_fixed_date_is_not
    @in_region_rule.expects(:call).twice.returns(true)
    @holidays_by_month_repo.expects(:all).at_most_once.returns(
      1 => [{ mday: 14, name: "InDriver", regions: @regions }],
      8 => [
        { mday: 15, name: "Lunar", regions: @regions, function: "func-id", function_arguments: [:year] },
        { mday: 15, name: "Fixed", regions: @regions },
      ],
    )

    @custom_method_processor.expects(:call).once.with(
      { year: 2015, month: 8, day: 15, region: :us }, "func-id", [:year], nil,
    ).returns(Date.civil(2015, 9, 27))

    assert_equal(
      [
        { date: Date.civil(2015, 1, 14), name: "InDriver", regions: [:us] },
        { date: Date.civil(2015, 9, 27), name: "Lunar", regions: [:us] },
      ],
      @subject.call(@dates_driver, @regions, @options)
    )
  end

  def test_function_outside_driver_is_evaluated_once_per_year
    @holidays_by_month_repo.stubs(:all).returns(
      8 => [{ mday: 15, name: "Lunar", regions: @regions, function: "func-id", function_arguments: [:year] }],
    )
    @in_region_rule.expects(:call).twice.returns(true)

    [2015, 2016].each do |year|
      @custom_method_processor.expects(:call).once.with(
        { year: year, month: 8, day: 15, region: :us }, "func-id", [:year], nil,
      ).returns(Date.civil(year, 9, 27))
    end

    result = @subject.call({ 2015 => [0, 1, 2], 2016 => [0, 1] }, @regions, @options)
    assert_equal [Date.civil(2015, 9, 27), Date.civil(2016, 9, 27)], result.map { |h| h[:date] }
  end

  # The dates driver pads a query with a border month from the neighbouring
  # year. Data missing for that padding year must not fail a query whose own
  # dates are covered.
  def test_unsupported_year_in_border_padding_year_is_skipped
    @holidays_by_month_repo.stubs(:all).returns(
      8 => [{ mday: 15, name: "Lunar", regions: @regions, function: "func-id", function_arguments: [:year] }],
    )
    @in_region_rule.expects(:call).twice.returns(true)

    @custom_method_processor.expects(:call).with(
      { year: 2100, month: 8, day: 15, region: :us }, "func-id", [:year], nil,
    ).returns(Date.civil(2100, 9, 18))
    @custom_method_processor.expects(:call).with(
      { year: 2101, month: 8, day: 15, region: :us }, "func-id", [:year], nil,
    ).raises(Holidays::UnsupportedYearError)

    result = @subject.call({ 2100 => [0, 11, 12], 2101 => [0, 1] }, @regions, @options)
    assert_equal [Date.civil(2100, 9, 18)], result.map { |h| h[:date] }
  end

  def test_unsupported_year_in_requested_year_raises
    @holidays_by_month_repo.stubs(:all).returns(
      8 => [{ mday: 15, name: "Lunar", regions: @regions, function: "func-id", function_arguments: [:year] }],
    )
    @in_region_rule.stubs(:call).returns(true)
    @custom_method_processor.stubs(:call).raises(Holidays::UnsupportedYearError)

    assert_raises(Holidays::UnsupportedYearError) do
      @subject.call({ 2100 => [0, 12], 2101 => [0, 1, 2] }, @regions, @options)
    end
  end

  # A holiday split across several rules (e.g. one per group of sub-regions)
  # is one holiday, so rules that land on the same date under the same name
  # merge into one entry whose regions are the union, in first-seen order.
  def test_same_name_same_date_from_several_rules_merges_into_one_entry
    @holidays_by_month_repo.stubs(:all).returns(
      1 => [
        { mday: 1, name: "New Year", regions: [:ca] },
        { mday: 1, name: "Other", regions: [:ca] },
        { mday: 1, name: "New Year", regions: [:ca_bc, :ca] },
        { mday: 1, name: "New Year", regions: [:ca_qc] },
      ],
    )
    @in_region_rule.stubs(:call).returns(true)

    assert_equal(
      [
        { date: Date.civil(2015, 1, 1), name: "New Year", regions: [:ca, :ca_bc, :ca_qc] },
        { date: Date.civil(2015, 1, 1), name: "Other", regions: [:ca] },
      ],
      @subject.call(@dates_driver, [:ca_], @options),
    )
  end

  def test_same_name_on_different_dates_stays_separate
    @holidays_by_month_repo.stubs(:all).returns(
      1 => [
        { mday: 1, name: "Holiday", regions: [:ca] },
        { mday: 2, name: "Holiday", regions: [:ca_bc] },
      ],
    )
    @in_region_rule.stubs(:call).returns(true)

    assert_equal(
      [
        { date: Date.civil(2015, 1, 1), name: "Holiday", regions: [:ca] },
        { date: Date.civil(2015, 1, 2), name: "Holiday", regions: [:ca_bc] },
      ],
      @subject.call(@dates_driver, [:ca_], @options),
    )
  end

  # Merging compares the final date, after observed handling: rules that share
  # a calendar date but observe it on different days stay separate.
  def test_merge_uses_the_observed_date
    @holidays_by_month_repo.stubs(:all).returns(
      1 => [
        { mday: 1, name: "Holiday", regions: [:ca], observed: "to-monday" },
        { mday: 1, name: "Holiday", regions: [:ca_bc], observed: "to-tuesday" },
        { mday: 1, name: "Holiday", regions: [:ca_qc], observed: "to-monday" },
      ],
    )
    @in_region_rule.stubs(:call).returns(true)
    @custom_method_processor.stubs(:call).with(anything, "to-monday", [:date]).returns(Date.civil(2015, 1, 5))
    @custom_method_processor.stubs(:call).with(anything, "to-tuesday", [:date]).returns(Date.civil(2015, 1, 6))

    assert_equal(
      [
        { date: Date.civil(2015, 1, 5), name: "Holiday", regions: [:ca, :ca_qc] },
        { date: Date.civil(2015, 1, 6), name: "Holiday", regions: [:ca_bc] },
      ],
      @subject.call(@dates_driver, [:ca_], [:observed]),
    )
  end
end
