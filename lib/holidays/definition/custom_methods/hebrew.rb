require 'date'

module Holidays
  module Definition
    module CustomMethods
      # Jewish holidays, calculated from the Hebrew calendar
      # (Holidays::DateCalculator::HebrewDate) and shared by every region that
      # has them.
      #
      # A Jewish holiday starts at sunset. The date returned is the day that
      # follows, so Hanukkah 2026, whose first candle is lit on the evening of
      # December 4, is 2026-12-05.
      module HEBREW
        NISAN = 1
        IYAR = 2
        TISHREI = 7
        KISLEV = 9

        class << self
          # First day of Passover, 15 Nisan.
          def passover(year)
            spring_date(year, NISAN, 15)
          end

          # Israel's Independence Day, 5 Iyar. It is moved so that neither it
          # nor Memorial Day, the day before, touches Shabbat: a Friday or
          # Saturday goes back to Thursday and, since 2004, a Monday goes on
          # to Tuesday.
          def yom_haatzmaut(year)
            date = spring_date(year, IYAR, 5)

            if date.friday?
              date - 1
            elsif date.saturday?
              date - 2
            elsif date.monday? && year >= 2004
              date + 1
            else
              date
            end
          end

          # First day of Rosh Hashanah, 1 Tishrei.
          def rosh_hashanah(year)
            autumn_date(year, TISHREI, 1)
          end

          # 10 Tishrei.
          def yom_kippur(year)
            autumn_date(year, TISHREI, 10)
          end

          # First day of Hanukkah, 25 Kislev.
          def hanukkah(year)
            autumn_date(year, KISLEV, 25)
          end

          private

          # The Hebrew year changes in autumn, so a Gregorian year covers
          # parts of two of them.
          def spring_date(year, hebrew_month, hebrew_day)
            Holidays::Factory::DateCalculator.hebrew_date.to_gregorian(year + 3760, hebrew_month, hebrew_day)
          end

          def autumn_date(year, hebrew_month, hebrew_day)
            Holidays::Factory::DateCalculator.hebrew_date.to_gregorian(year + 3761, hebrew_month, hebrew_day)
          end
        end
      end
    end
  end
end
