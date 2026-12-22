require 'simplecov'

# JRuby coverage reporting is inaccurate without --debug mode, resulting in
# artificially low numbers. Skip the minimum coverage check under JRuby.
SimpleCov.minimum_coverage 90 unless RUBY_PLATFORM == 'java' || RUBY_PATCHLEVEL == -1 || ENV['SMOKE_TEST'] || ENV['CONTRACT_TEST']

SimpleCov.add_filter [
  # Apparently simplecov doesn't automatically filter 'spec' or 'test' so we
  # have to do it manually.
  'test',

  # Only filtered because I tend to not see value in testing factories.
  'lib/holidays/factory/',

  # jruby coverage flips out here and doesn't count much of the large date
  # arrays used by this class. This results in an extremely low reported
  # coverage for this specific file but only in jruby, not other ruby versions.
  # Since it obliterates coverage percentages I'll filter it until I can come
  # up with a solution.
  'lib/holidays/date_calculator/lunar_date.rb',
]

# One process of a parallel run covers only part of the code, so it keeps its
# result in its own folder and the minimum is checked on the merged report.
if ENV['TEST_GROUP']
  SimpleCov.command_name ENV['TEST_GROUP']
  SimpleCov.coverage_dir "reports/parallel/#{ENV['TEST_GROUP']}"
  SimpleCov.minimum_coverage 0
  SimpleCov.formatter SimpleCov::Formatter::SimpleFormatter
elsif ENV['MERGE_COVERAGE']
  # Kept apart so a later single-process run does not add this result to its own.
  SimpleCov.coverage_dir 'reports/merged'
else
  SimpleCov.coverage_dir 'reports/coverage'
end

if ENV['MERGE_COVERAGE']
  SimpleCov.collate Dir['reports/parallel/*/.resultset.json']
else
  SimpleCov.start
end
