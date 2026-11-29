require File.expand_path(File.dirname(__FILE__)) + '/../../../test_helper'

require 'holidays/definition/custom_methods/kr'
require File.join(Holidays::FULL_DEFINITIONS_PATH, 'kr')

# Korean substitute holidays (대체공휴일), definitions issue #69. A holiday on
# a Sunday (or, for some holidays, a Saturday), or two holidays on one day,
# gives the first following weekday that is not already a holiday or a
# substitute. kr_substitute_holiday(year, n, region) returns the nth such
# substitute of the year, or nil when the year has fewer.
#
# Expected dates come from python-holidays 0.109 (holidays.KR).
class KRCustomMethodsTests < Test::Unit::TestCase
  SUBSTITUTES = {
    2014 => %w[2014-09-10],
    2015 => %w[2015-09-29],
    2016 => %w[2016-02-10],
    2017 => %w[2017-01-30 2017-10-06],
    2018 => %w[2018-05-07 2018-09-26],
    2019 => %w[2019-05-06],
    2020 => %w[2020-01-27],
    2021 => %w[2021-08-16 2021-10-04 2021-10-11],
    2022 => %w[2022-09-12 2022-10-10],
    2023 => %w[2023-01-24 2023-05-29],
    2024 => %w[2024-02-12 2024-05-06],
    2025 => %w[2025-03-03 2025-05-06 2025-10-08],
  }.freeze

  def setup
    @subject = Holidays::Definition::CustomMethods::KR
    @subject.reset_kr_substitutes
  end

  def teardown
    @subject.reset_kr_substitutes
  end

  def test_substitutes_match_python_holidays
    SUBSTITUTES.each do |year, expected|
      assert_equal expected, substitutes_of(year), "year #{year}"
    end
  end

  # The definition generator binds arguments by these names, so they must
  # match the YAML call kr_substitute_holiday(year, day, region).
  def test_parameter_names_match_the_definition_call
    assert_equal [:year, :day, :region], @subject.method(:kr_substitute_holiday).parameters.map(&:last)
  end

  def test_returns_nil_past_the_last_substitute_of_the_year
    assert_nil @subject.kr_substitute_holiday(2014, 2, :kr)
    assert_nil @subject.kr_substitute_holiday(2014, 10, :kr)
  end

  def test_no_substitutes_before_2014
    # Seollal 2012-01-22 fell on a Sunday, before the substitute law.
    assert_nil @subject.kr_substitute_holiday(2012, 1, :kr)
  end

  def test_two_holidays_on_one_day_give_one_substitute
    # 2025-05-05 is both 어린이날 and 석가탄신일.
    holidays = [[Date.civil(2025, 5, 5), '어린이날'], [Date.civil(2025, 5, 5), '석가탄신일']]

    assert_equal [Date.civil(2025, 5, 6)], @subject.kr_substitutes_from(holidays)
  end

  def test_buddhas_birthday_under_its_new_name_gets_a_substitute
    # 2026-05-24 is a Sunday. Buddha's Birthday is named 부처님오신날 from 2018.
    assert_equal [Date.civil(2026, 5, 25)], @subject.kr_substitutes_from([[Date.civil(2026, 5, 24), '부처님오신날']])
  end

  def test_saturday_counts_only_for_weekend_holidays
    assert_equal [Date.civil(2027, 5, 3)], @subject.kr_substitutes_from([[Date.civil(2027, 5, 1), '노동절']])
    assert_equal [], @subject.kr_substitutes_from([[Date.civil(2034, 2, 18), '설날']])
  end

  def test_holiday_is_not_eligible_before_its_first_year
    # 2021-07-17 is a Saturday, 2022-05-01 a Sunday.
    holidays = [[Date.civil(2021, 7, 17), '제헌절'], [Date.civil(2022, 5, 1), '노동절']]

    assert_equal [], @subject.kr_substitutes_from(holidays)
  end

  def test_ineligible_holiday_on_a_sunday_gives_no_substitute
    holidays = [[Date.civil(2023, 1, 1), '신정'], [Date.civil(2023, 6, 6), '현충일']]

    assert_equal [], @subject.kr_substitutes_from(holidays)
  end

  def test_substitute_skips_holidays_weekends_and_earlier_substitutes
    # Chuseok 2036 is Oct 3-5, Oct 3 is also 개천절 and Oct 5 is a Sunday.
    holidays = [
      [Date.civil(2036, 10, 3), '개천절'], [Date.civil(2036, 10, 3), '추석 연휴'],
      [Date.civil(2036, 10, 4), '추석'], [Date.civil(2036, 10, 5), '추석 연휴'],
    ]

    assert_equal [Date.civil(2036, 10, 6), Date.civil(2036, 10, 7)], @subject.kr_substitutes_from(holidays)
  end

  def test_ignores_informal_holidays_and_its_own_entries
    by_month = Holidays::KR.holidays_by_month.merge(
      0 => [{:mday => 1, :function => 'kr_substitute_holiday(year, day, region)',
             :function_arguments => [:year, :day, :region], :name => '대체공휴일', :regions => [:kr]},
            {:mday => 2, :function => 'kr_substitute_holiday(year, month, day, region)',
             :function_arguments => [:year, :month, :day, :region], :name => '대체공휴일', :regions => [:kr]}],
      7 => [{:mday => 17, :type => :informal, :name => '제헌절', :regions => [:kr]}],
    )
    Holidays::KR.stubs(:holidays_by_month).returns(by_month)

    # 2027-07-17 is a Saturday; informal 제헌절 must not trigger a substitute.
    assert_not_include substitutes_of(2027), '2027-07-19'
  end

  def test_reads_week_and_wday_entries
    # A made-up 어린이날 on the first Sunday of May: 2027-05-02.
    by_month = Holidays::KR.holidays_by_month.merge(5 => [{:week => 1, :wday => 0, :name => '어린이날', :regions => [:kr]}])
    Holidays::KR.stubs(:holidays_by_month).returns(by_month)

    assert_include substitutes_of(2027), '2027-05-03'
  end

  private

  def substitutes_of(year)
    (1..10).map { |n| @subject.kr_substitute_holiday(year, n, :kr) }.compact.map(&:to_s)
  end
end
