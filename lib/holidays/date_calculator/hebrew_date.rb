require 'date'

module Holidays
  module DateCalculator
    # Arithmetic Hebrew calendar, as fixed since the 4th century and used for
    # every Jewish holiday today. Unlike the Islamic calendar it does not
    # depend on sightings or proclamations, so the result is exact.
    #
    # Algorithm from Reingold and Dershowitz, "Calendrical Calculations".
    # Months are numbered from Nisan = 1, while the year number changes at
    # Tishrei = 7. Adar is 12, and Adar II, which only leap years have, is 13.
    class HebrewDate
      # Julian day number of 1 Tishrei of year 1 (Monday, 7 October 3761 BCE
      # proleptic Julian).
      EPOCH_JDN = 347998

      TISHREI = 7

      def to_gregorian(hebrew_year, hebrew_month, hebrew_day)
        days_before_month = months_before(hebrew_year, hebrew_month).sum { |month| days_in_month(hebrew_year, month) }

        Date.jd(new_year_jdn(hebrew_year) + days_before_month + hebrew_day - 1)
      end

      private

      # The months of the year that precede the given one, in calendar order
      # from Tishrei.
      def months_before(year, month)
        return (TISHREI...month).to_a if month >= TISHREI

        last_month = leap_year?(year) ? 13 : 12
        (TISHREI..last_month).to_a + (1...month).to_a
      end

      def leap_year?(year)
        (7 * year + 1) % 19 < 7
      end

      def days_in_month(year, month)
        case month
        when 2, 4, 6, 10, 13 then 29
        when 8 then days_in_year(year) % 10 == 5 ? 30 : 29
        when 9 then days_in_year(year) % 10 == 3 ? 29 : 30
        when 12 then leap_year?(year) ? 30 : 29
        else 30
        end
      end

      def days_in_year(year)
        new_year_jdn(year + 1) - new_year_jdn(year)
      end

      # Rosh Hashanah. On top of the weekday rule in #elapsed_days it is
      # postponed when a year would otherwise have an impossible length.
      def new_year_jdn(year)
        previous, current, following = [year - 1, year, year + 1].map { |y| elapsed_days(y) }

        postponement =
          if following - current == 356
            2
          elsif current - previous == 382
            1
          else
            0
          end

        EPOCH_JDN + current + postponement
      end

      # Days from the epoch to the mean new moon of the year's Tishrei, moved
      # a day later when that would put Rosh Hashanah on a Sunday, Wednesday
      # or Friday. An hour has 1080 parts, so a day has 25920 and a mean lunar
      # month 29 days and 13753 parts.
      def elapsed_days(year)
        months = (235 * year - 234) / 19
        days = 29 * months + (12084 + 13753 * months) / 25920

        (3 * (days + 1)) % 7 < 3 ? days + 1 : days
      end
    end
  end
end
