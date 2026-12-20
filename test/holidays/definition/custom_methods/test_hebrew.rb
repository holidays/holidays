require File.expand_path(File.dirname(__FILE__)) + '/../../../test_helper'

require 'holidays/definition/custom_methods/hebrew'

class HebrewCustomMethodsTests < Test::Unit::TestCase
  METHODS = %i[passover yom_haatzmaut rosh_hashanah yom_kippur hanukkah].freeze

  # Reference dates from hebcal.com, in the order of METHODS.
  EXPECTED = %w[
    2014-04-15 2014-05-06 2014-09-25 2014-10-04 2014-12-17
    2015-04-04 2015-04-23 2015-09-14 2015-09-23 2015-12-07
    2016-04-23 2016-05-12 2016-10-03 2016-10-12 2016-12-25
    2017-04-11 2017-05-02 2017-09-21 2017-09-30 2017-12-13
    2018-03-31 2018-04-19 2018-09-10 2018-09-19 2018-12-03
    2019-04-20 2019-05-09 2019-09-30 2019-10-09 2019-12-23
    2020-04-09 2020-04-29 2020-09-19 2020-09-28 2020-12-11
    2021-03-28 2021-04-15 2021-09-07 2021-09-16 2021-11-29
    2022-04-16 2022-05-05 2022-09-26 2022-10-05 2022-12-19
    2023-04-06 2023-04-26 2023-09-16 2023-09-25 2023-12-08
    2024-04-23 2024-05-14 2024-10-03 2024-10-12 2024-12-26
    2025-04-13 2025-05-01 2025-09-23 2025-10-02 2025-12-15
    2026-04-02 2026-04-22 2026-09-12 2026-09-21 2026-12-05
    2027-04-22 2027-05-12 2027-10-02 2027-10-11 2027-12-25
    2028-04-11 2028-05-02 2028-09-21 2028-09-30 2028-12-13
    2029-03-31 2029-04-19 2029-09-10 2029-09-19 2029-12-02
    2030-04-18 2030-05-08 2030-09-28 2030-10-07 2030-12-21
    2031-04-08 2031-04-29 2031-09-18 2031-09-27 2031-12-10
    2032-03-27 2032-04-15 2032-09-06 2032-09-15 2032-11-28
    2033-04-14 2033-05-04 2033-09-24 2033-10-03 2033-12-17
    2034-04-04 2034-04-25 2034-09-14 2034-09-23 2034-12-07
    2035-04-24 2035-05-15 2035-10-04 2035-10-13 2035-12-26
    2036-04-12 2036-05-01 2036-09-22 2036-10-01 2036-12-14
    2037-03-31 2037-04-21 2037-09-10 2037-09-19 2037-12-03
    2038-04-20 2038-05-11 2038-09-30 2038-10-09 2038-12-22
    2039-04-09 2039-04-28 2039-09-19 2039-09-28 2039-12-12
    2040-03-29 2040-04-18 2040-09-08 2040-09-17 2040-11-30
  ].each_slice(METHODS.size).to_a.freeze

  def test_every_holiday_matches_the_reference_dates
    EXPECTED.each do |dates|
      year = Date.parse(dates.first).year

      METHODS.zip(dates).each do |method, date|
        assert_equal date, Holidays::Definition::CustomMethods::HEBREW.public_send(method, year).to_s, "#{method} #{year}"
      end
    end
  end

  # 5 Iyar is a Monday in 1990, 1993, 1997 and 2004.
  def test_yom_haatzmaut_only_leaves_a_monday_from_2004
    %w[
      1990-04-30 1991-04-18 1992-05-07 1993-04-26
      1994-04-14 1995-05-04 1996-04-24 1997-05-12
      1998-04-30 1999-04-21 2000-05-10 2001-04-26
      2002-04-17 2003-05-07 2004-04-27 2005-05-12
    ].each do |date|
      year = Date.parse(date).year

      assert_equal date, Holidays::Definition::CustomMethods::HEBREW.yom_haatzmaut(year).to_s
    end
  end

  def test_us_tx_has_rosh_hashanah_and_yom_kippur_in_every_year
    (1970..2050).each do |year|
      names = Holidays.year_holidays([:us_tx], Date.civil(year, 1, 1)).map { |h| h[:name] }

      assert_includes names, 'Rosh Hashanah', year.to_s
      assert_includes names, 'Yom Kippur', year.to_s
    end
  end
end
