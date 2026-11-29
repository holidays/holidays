module Holidays
  module Definition
    module CustomMethods
      # kr custom holiday calculations.
      module KR
        SUBSTITUTE_FUNCTION = "kr_substitute_holiday".freeze

        # Holidays that get a substitute (대체공휴일), by name, with the kind
        # of trigger and the first year the substitute applies. A :sunday
        # holiday triggers on a Sunday, a :weekend one on a Saturday or
        # Sunday; any of them also triggers when it shares its day with
        # another holiday.
        SUBSTITUTE_RULES = {
          "설날 연휴" => [:sunday, 2014], "설날" => [:sunday, 2014],
          "추석 연휴" => [:sunday, 2014], "추석" => [:sunday, 2014],
          "어린이날" => [:weekend, 2014],
          "광복절" => [:weekend, 2021], "개천절" => [:weekend, 2021], "한글날" => [:weekend, 2021],
          "3·1절" => [:weekend, 2022],
          "석가탄신일" => [:weekend, 2023], "부처님오신날" => [:weekend, 2023],
          "크리스마스" => [:weekend, 2023],
          "노동절" => [:weekend, 2026], "제헌절" => [:weekend, 2026],
        }.freeze

        class << self
          # Seollal eve is the day before Seollal (Korean New Year), which is
          # the first day of the first lunar month.
          def kr_seollal_eve(year, region)
            Holidays::Factory::Definition.custom_methods_repository.find("lunar_to_solar(year, month, day, region)").call(year, 1, 1, region) - 1
          end

          # Returns the day-th substitute holiday (대체공휴일) of the year in date
          # order, or nil when the year has fewer. The parameter names are read
          # by the definition generator, so +day+ must stay +day+.
          def kr_substitute_holiday(year, day, region)
            @substitutes ||= {}
            @substitutes[[year, region]] ||= kr_substitutes_from(formal_holidays(year, region))
            @substitutes[[year, region]][day - 1]
          end

          # Forgets the remembered substitutes, e.g. after the kr definitions
          # change.
          def reset_kr_substitutes
            @substitutes = nil
          end

          # Returns the substitute dates, in date order, for a list of
          # [date, name] holiday pairs.
          def kr_substitutes_from(holidays)
            holiday_dates = holidays.map(&:first)
            assigned = []

            trigger_dates(holidays).each do |date|
              substitute = date + 1
              substitute += 1 while weekend?(substitute) || holiday_dates.include?(substitute) || assigned.include?(substitute)
              assigned << substitute
            end

            assigned
          end

          private

          def trigger_dates(holidays)
            counts = holidays.map(&:first).tally

            holidays.select { |date, name| triggers?(date, name, counts) }.map(&:first).uniq.sort
          end

          def triggers?(date, name, counts)
            kind, first_year = SUBSTITUTE_RULES[name]
            return false if kind.nil? || date.year < first_year

            date.sunday? || (date.saturday? && kind == :weekend) || counts[date] > 1
          end

          def weekend?(date)
            date.saturday? || date.sunday?
          end

          # The year's formal kr holidays as [date, name] pairs, read from the
          # generated definitions. The substitute entries themselves are left
          # out, so building this list never calls back into
          # kr_substitute_holiday.
          def formal_holidays(year, region)
            Holidays::KR.holidays_by_month.flat_map do |month, defs|
              defs.select { |h| formal_in?(h, year) }.map { |h| [holiday_date(h, year, month, region), h[:name]] }
            end.select { |date, _| date && date.year == year }
          end

          def formal_in?(h, year)
            return false if h[:function].to_s.split("(").first == SUBSTITUTE_FUNCTION
            return false if [:informal, "informal"].include?(h[:type])

            h[:year_ranges].nil? || Holidays::Finder::Rules::YearRange.call(year, h[:year_ranges])
          end

          def holiday_date(h, year, month, region)
            return fixed_date(h, year, month) unless h[:function]

            Holidays::Factory::Definition.function_processor.call(
              { year: year, month: month, day: h[:mday], region: region },
              h[:function], h[:function_arguments], h[:function_modifier],
            )
          end

          def fixed_date(h, year, month)
            mday = h[:mday] || Holidays::Factory::DateCalculator.day_of_month_calculator.call(year, month, h[:week], h[:wday])
            Date.civil(year, month, mday)
          end
        end
      end
    end
  end
end
