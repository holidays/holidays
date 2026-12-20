require File.expand_path(File.dirname(__FILE__)) + '/../../test_helper'

require 'holidays/date_calculator/hebrew_date.rb'

class HebrewDateCalculatorTests < Test::Unit::TestCase
  def setup
    @subject = Holidays::DateCalculator::HebrewDate.new
  end

  # The first day of every month, from hebcal.com.
  def test_to_gregorian_in_a_leap_year_with_a_short_heshvan_and_kislev
    assert_month_starts(5784, {
      7 => '2023-09-16',
      8 => '2023-10-16',
      9 => '2023-11-14',
      10 => '2023-12-13',
      11 => '2024-01-11',
      12 => '2024-02-10',
      13 => '2024-03-11',
      1 => '2024-04-09',
      2 => '2024-05-09',
      3 => '2024-06-07',
      4 => '2024-07-07',
      5 => '2024-08-05',
      6 => '2024-09-04',
    })
  end

  def test_to_gregorian_in_an_ordinary_year_with_a_long_heshvan_and_kislev
    assert_month_starts(5785, {
      7 => '2024-10-03',
      8 => '2024-11-02',
      9 => '2024-12-02',
      10 => '2025-01-01',
      11 => '2025-01-30',
      12 => '2025-03-01',
      1 => '2025-03-30',
      2 => '2025-04-29',
      3 => '2025-05-28',
      4 => '2025-06-27',
      5 => '2025-07-26',
      6 => '2025-08-25',
    })
  end

  # Keeping 5745 as is would make it 356 days long, and the year before 5766
  # 382. Neither is a possible length, so Rosh Hashanah moves by two days and
  # by one.
  def test_to_gregorian_postpones_rosh_hashanah_to_avoid_impossible_year_lengths
    assert_equal '1984-09-27', @subject.to_gregorian(5745, 7, 1).to_s
    assert_equal '2005-10-04', @subject.to_gregorian(5766, 7, 1).to_s
  end

  private

  def assert_month_starts(hebrew_year, month_starts)
    month_starts.each do |month, date|
      assert_equal date, @subject.to_gregorian(hebrew_year, month, 1).to_s, "month #{month}"
    end
  end
end
