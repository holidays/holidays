require 'holidays/errors'

module Holidays
  module Finder
    module Context
      class Search
        def initialize(holidays_by_month_repo, custom_method_processor, day_of_month_calculator, rules)
          @holidays_by_month_repo = holidays_by_month_repo
          @custom_method_processor = custom_method_processor
          @day_of_month_calculator = day_of_month_calculator
          @rules = rules
        end

        def call(dates_driver, regions, options)
          validate!(dates_driver)

          holidays = []
          dates_driver.each do |year, months|
            candidates(months).each do |month, h|
              next unless applicable?(year, h, regions, options)

              year_dates(year, months, month, h, regions, options).each do |d|
                holidays << {:date => d, :name => h[:name], :regions => h[:regions]}
              end
            end
          end

          merge_same_holidays(holidays).sort_by.with_index do |h, i|
            direct = h[:regions].any? { |r| regions.include?(r) } ? 0 : 1
            [direct, i]
          end
        end

        private

        # A holiday split across several rules (e.g. one rule per group of
        # sub-regions) is still one holiday, so results with the same name and
        # the same final date become one entry whose regions are the union, in
        # first-seen order.
        def merge_same_holidays(holidays)
          holidays.each_with_object({}) do |h, merged|
            key = [h[:name], h[:date]]
            if merged.key?(key)
              merged[key][:regions] |= h[:regions]
            else
              merged[key] = h
            end
          end.values
        end

        def validate!(dates_driver)
          #FIXME This should give some kind of error message that indicates the
          #      problem.
          raise ArgumentError if dates_driver.nil? || dates_driver.empty?

          dates_driver.each do |year, months|
            months.each do |month|
              raise ArgumentError unless month >= 0 && month <= 12
            end
          end
        end

        # Returns [month, definition] pairs to evaluate for one year of the dates
        # driver. Fixed-date definitions only matter in the driver's months, but a
        # function (e.g. a lunar date filed under its lunar month) can land several
        # months away from the month it is filed under, so every function definition
        # is evaluated, once, regardless of its month.
        # See https://github.com/holidays/holidays/issues/519
        def candidates(months)
          by_month = @holidays_by_month_repo.all

          in_driver = months.flat_map do |month|
            (by_month[month] || []).map { |h| [month, h] }
          end

          outside_driver = (by_month.keys - months).sort.flat_map do |month|
            by_month[month].select { |h| h[:function] }.map { |h| [month, h] }
          end

          in_driver + outside_driver
        end

        # A year that only pads the query with a border month (see
        # DatesDriverBuilder#add_border_months) may lie past the data a
        # calculation supports, e.g. lunar year 2101. Dates of such a year are
        # outside the query anyway, so they are skipped rather than failing
        # the query. A year the query actually covers still raises.
        def year_dates(year, months, month, h, regions, options)
          holiday_dates(year, month, h, regions, options)
        rescue Holidays::UnsupportedYearError
          raise unless border_padding?(months)

          []
        end

        # Every date in the query adds its own month and a neighbouring one to
        # its year, so a year holding a single month (besides the variable
        # month 0) is only there as border padding.
        def border_padding?(months)
          (months - [0]).size == 1
        end

        def applicable?(year, h, regions, options)
          return false if informal_type?(h[:type]) && !informal_set?(options)
          return false unless @rules[:in_region].call(regions, h[:regions], h[:excluded_regions])
          return true unless h[:year_ranges]

          @rules[:year_range].call(year, h[:year_ranges])
        end

        def holiday_dates(year, month, h, regions, options)
          dates = if h[:function]
            custom_holidays(year, month, h, regions)
          else
            [build_date(year, month, h, regions)].compact
          end

          return dates unless observed_set?(options) && h[:observed]

          dates.map { |d| build_observed_date(d, regions, h) }
        end

        def informal_type?(type)
          type && [:informal, 'informal'].include?(type)
        end

        def informal_set?(options)
          options && options.include?(:informal) == true
        end

        def observed_set?(options)
          options && options.include?(:observed) == true
        end

        def build_date(year, month, h, queried_regions)
          current_month = month
          current_day = h[:mday] || @day_of_month_calculator.call(year, month, h[:week], h[:wday])

          # Silently skip bad mdays
          #TODO Should we be doing something different here? We have no concept of logging right now. Maybe we should add it?
          Date.civil(year, current_month, current_day) rescue nil
        end

        def custom_holidays(year, month, h, queried_regions)
          effective_regions = queried_regions & h[:regions]
          effective_regions = [queried_regions.first] if effective_regions.empty?

          effective_regions.each_with_object([]) do |region, dates|
            result = @custom_method_processor.call(
              { year: year, month: month, day: h[:mday], region: region },
              h[:function], h[:function_arguments], h[:function_modifier],
            )

            #FIXME The result should always be present, see https://github.com/holidays/holidays/issues/204 for more information
            next if result.nil?

            date = Date.civil(year, result.month, result.mday) rescue nil
            dates << date if date
          end.uniq
        end

        # When the queried region is :any (or no holiday_regions are provided), fall back
        # to the holiday's own first region. Otherwise use the first queried region that
        # also appears in the holiday's region list so that region-specific function
        # implementations resolve correctly even when a holiday definition is shared across
        # multiple regions.
        def build_custom_method_input(year, month, day, queried_regions, holiday_regions = nil)
          effective_region = if holiday_regions.nil? || queried_regions.include?(:any)
            queried_regions.first
          else
            (queried_regions & holiday_regions).first || holiday_regions.first
          end

          {
            year: year,
            month: month,
            day: day,
            region: effective_region,
          }
        end

        # Observed methods default to taking only a date, but they may declare
        # additional arguments such as :region so that a single definition shared
        # across regions can observe differently in one of them.
        def build_observed_date(date, regions, h)
          @custom_method_processor.call(
            build_custom_method_input(date.year, date.month, date.day, regions),
            h[:observed],
            h[:observed_arguments] || [:date],
          )
        end
      end
    end
  end
end
