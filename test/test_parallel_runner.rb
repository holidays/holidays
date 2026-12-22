require File.expand_path(File.dirname(__FILE__)) + '/test_helper'
require 'rbconfig'
require 'stringio'
require 'parallel_runner'

class ParallelRunnerTest < Test::Unit::TestCase
  PASSING = "puts '3 tests, 5 assertions, 0 failures, 0 errors'"

  def test_every_test_file_is_in_exactly_one_file_group
    files = ParallelRunner.file_groups(Dir['test/**/test_*.rb']).flatten

    assert_equal Dir['test/**/test_*.rb'].sort - [ParallelRunner::SMOKE_FILE], files.sort
  end

  def test_every_smoke_test_is_selected_by_exactly_one_smoke_group
    names = %w[test_a test_b test_c test_d test_e test_f test_g]
    source = names.map { |name| "  def #{name}\n  end\n" }.join

    selected = ParallelRunner.smoke_filters(source).flat_map { |filter| select(names, filter) }

    assert_equal names, selected.sort
  end

  def test_smoke_test_missed_by_the_source_scan_still_runs
    filters = ParallelRunner.smoke_filters("def test_a\nend\ndef test_b\nend\ndef test_c\nend\n")

    assert_equal 1, filters.count { |filter| select(['test_defined_dynamically'], filter).any? }
  end

  def test_passes_and_adds_up_counts_when_every_process_passes
    success, output = run_scripts(PASSING, PASSING)

    assert success
    assert_match(/6 tests, 10 assertions/, output)
  end

  def test_fails_and_shows_output_when_one_process_fails
    success, output = run_scripts(PASSING, "#{PASSING}; puts 'broken thing'; exit 1")

    assert !success
    assert_match(/broken thing/, output)
  end

  def test_fails_when_a_process_reports_no_tests
    assert !run_scripts(PASSING, "puts 'nothing ran'").first
    assert !run_scripts(PASSING, "puts '0 tests, 0 assertions'").first
  end

  def test_shows_output_that_is_not_valid_utf8
    success, output = run_scripts("#{PASSING}; $stdout.binmode.write(233.chr, 'broken thing'); exit 1")

    assert !success
    assert_match(/broken thing/, output)
  end

  private

  # Applies a test-unit name filter the way test-unit does.
  def select(names, filter)
    option, pattern = filter.split('=', 2)
    regexp = Regexp.new(pattern[1..-2])

    option == '--name' ? names.grep(regexp) : names.grep_v(regexp)
  end

  def run_scripts(*scripts)
    commands = scripts.each_with_index.to_h do |script, i|
      ["group#{i}", [RbConfig.ruby, '--disable-gems', '-e', script]]
    end
    out = StringIO.new

    [ParallelRunner.new(commands, out).call, out.string]
  end
end
