require 'open3'
require 'rbconfig'

# Runs the test suite in several Ruby processes at once. Each process writes
# its own coverage result, which the caller merges afterwards.
class ParallelRunner
  SMOKE_FILE = 'test/smoke/test_smoke.rb'
  FILE_GROUPS = 4
  SMOKE_GROUPS = 3
  LOAD_FILES = 'ARGV.each { |f| require File.expand_path(f) }; ARGV.clear'
  SUMMARY = /^(\d+) tests, (\d+) assertions/

  class << self
    # Returns { group name => command } covering the whole suite.
    def suite_commands
      ruby = [RbConfig.ruby, '-w', '-Ilib', '-Itest']

      files = file_groups(Dir['test/**/test_*.rb']).map { |group| [*ruby, '-e', LOAD_FILES, *group] }
      smoke = smoke_filters(File.read(SMOKE_FILE)).map { |filter| [*ruby, SMOKE_FILE, filter] }

      name_groups('files', files).merge(name_groups('smoke', smoke))
    end

    def file_groups(files)
      deal(files.sort - [SMOKE_FILE], FILE_GROUPS)
    end

    # The smoke file is by far the slowest, so it is split by test name. The
    # last group runs everything the other groups do not name, so a test this
    # scan cannot see still runs.
    def smoke_filters(source)
      *named, _rest = deal(source.scan(/^\s*def (test_\w+)/).flatten, SMOKE_GROUPS)

      named.map { |names| "--name=#{pattern(names)}" } << "--ignore-name=#{pattern(named.flatten)}"
    end

    private

    def deal(items, count)
      groups = Array.new(count) { [] }
      items.each_with_index { |item, i| groups[i % count] << item }
      groups
    end

    def pattern(names)
      "/\\A(?:#{names.join('|')})\\z/"
    end

    def name_groups(prefix, commands)
      commands.each_with_index.to_h { |command, i| ["#{prefix}-#{i + 1}", command] }
    end
  end

  def initialize(commands, out = $stdout)
    @commands = commands
    @out = out
  end

  # Returns true only when every process exits cleanly and ran some tests.
  def call
    results = run_all

    results.each { |name, output, passed| report(name, output, passed) }
    report_totals(results)

    results.all? { |_name, _output, passed| passed }
  end

  private

  def run_all
    threads = @commands.map do |name, command|
      Thread.new do
        output, status = Open3.capture2e({ 'TEST_GROUP' => name }, *command)
        output = output.scrub
        [name, output, status.success? && counts(output).first > 0]
      end
    end

    threads.map(&:value)
  end

  def counts(output)
    output.scan(SUMMARY).last.to_a.map(&:to_i).then { |found| found.empty? ? [0, 0] : found }
  end

  def report(name, output, passed)
    @out.puts output unless passed
    @out.puts "#{name}: #{passed ? 'passed' : 'FAILED'}, #{counts(output).first} tests"
  end

  def report_totals(results)
    tests, assertions = results.map { |_name, output, _passed| counts(output) }.transpose.map(&:sum)

    @out.puts "Total: #{tests} tests, #{assertions} assertions"
  end
end
