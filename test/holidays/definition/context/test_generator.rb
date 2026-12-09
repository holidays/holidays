require File.expand_path(File.dirname(__FILE__)) + '/../../../test_helper'

require 'holidays/definition/context/generator'

class GeneratorTests < Test::Unit::TestCase
  def setup
    @custom_method_parser = mock()
    @custom_method_source_decorator = mock()
    @custom_methods_repository = mock()

    @parsed_custom_method = Holidays::Definition::Entity::CustomMethod.new(
      name: 'custom_method',
      arguments: [:year, :month],
      source: "some source",
    )

    @test_parser = mock()
    @test_source_generator = mock()

    @module_source_generator = mock()

    @generator = Holidays::Definition::Context::Generator.new(
      @custom_method_parser,
      @custom_method_source_decorator,
      @custom_methods_repository,
      @test_parser,
      @test_source_generator,
      @module_source_generator,
    )
  end

  def test_parse_definition_files_raises_error_if_argument_is_nil
    assert_raises ArgumentError do
      @generator.parse_definition_files(nil)
    end
  end

  def test_parse_definition_files_raises_error_if_files_are_empty
    assert_raises ArgumentError do
      @generator.parse_definition_files([])
    end
  end

  def test_parse_definition_files_raises_error_for_unknown_function
    files = ['test/data/test_invalid_function_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})
    @custom_methods_repository.expects(:find).with('to_weekday_if_sunday(date)').returns(nil)

    error = assert_raises ArgumentError do
      @generator.parse_definition_files(files)
    end

    assert_match(/Unknown function 'to_weekday_if_sunday\(date\)'/, error.message)
  end

  def test_parse_definition_files_keeps_same_name_holidays_with_different_modifiers
    files = ['test/data/test_same_name_different_modifier_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})
    @custom_methods_repository.stubs(:find).with('easter(year)').returns(->(year) {})
    @test_parser.expects(:call).with(nil).returns([])

    rules_by_month = @generator.parse_definition_files(files)[1]

    assert_equal 2, rules_by_month[0].length
    assert_equal [nil, 1], rules_by_month[0].map { |r| r[:function_modifier] }
  end

  def test_parse_definition_files_correctly_parse_regions
    files = ['test/data/test_single_custom_holiday_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})

    @test_parser.expects(:call).with([{'given' => {'date' => '2013-06-20', 'regions' => ['custom_single_file']}, 'expect' => {'name' => 'Company Founding'}}]).returns(['parsed tests'])

    regions = @generator.parse_definition_files(files)[0]

    assert_equal [:custom_single_file], regions
  end

  def test_parse_definitions_files_correctly_parse_rules_by_month
    files = ['test/data/test_single_custom_holiday_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})

    @test_parser.expects(:call).with([{'given' => {'date' => '2013-06-20', 'regions' => ['custom_single_file']}, 'expect' => {'name' => 'Company Founding'}}]).returns(['parsed tests'])

    rules_by_month = @generator.parse_definition_files(files)[1]

    expected_rules_by_month = {
      6 => [
        {
          :mday    => 20,
          :name    => "Company Founding",
          :regions => [:custom_single_file]
        }
      ]
    }

    assert_equal expected_rules_by_month, rules_by_month
  end

  def test_parse_definition_files_symbolizes_excluded_regions
    files = ['test/data/test_excluded_regions_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})
    @test_parser.expects(:call).with(nil).returns([])

    regions, rules_by_month = @generator.parse_definition_files(files)

    assert_equal [:custom_excl, :custom_excl_hi, :custom_excl_ca], regions
    assert_equal(
      {:name => "Parent Day", :regions => [:custom_excl], :excluded_regions => [:custom_excl_hi], :mday => 19},
      rules_by_month[6][0],
    )
  end

  def test_parse_definition_files_drops_empty_excluded_regions
    files = ['test/data/test_excluded_regions_empty_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})
    @test_parser.expects(:call).with(nil).returns([])

    rules_by_month = @generator.parse_definition_files(files)[1]

    assert_equal({:name => "Empty Exclusion Day", :regions => [:custom_excl_empty], :mday => 20}, rules_by_month[6][0])
  end

  def test_parse_definition_files_does_not_merge_rules_with_different_exclusions
    files = ['test/data/test_excluded_regions_merge_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})
    @test_parser.expects(:call).with(nil).returns([])

    rules_by_month = @generator.parse_definition_files(files)[1]

    assert_equal 2, rules_by_month[6].length
    assert_equal [:custom_excl_merge], rules_by_month[6][0][:regions].flatten
    assert_equal [:custom_excl_merge_hi], rules_by_month[6][0][:excluded_regions]
    assert_equal [:custom_excl_other, :custom_excl_third], rules_by_month[6][1][:regions]
    assert_nil rules_by_month[6][1][:excluded_regions]
  end

  def test_parse_definition_files_merges_identical_rules_into_one_flat_region_list
    files = ['test/data/test_merged_regions_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})
    @test_parser.expects(:call).with(nil).returns([])

    rules_by_month = @generator.parse_definition_files(files)[1]

    assert_equal 1, rules_by_month[12].length
    assert_equal [:custom_merge_a, :custom_merge_b, :custom_merge_c], rules_by_month[12][0][:regions]
  end

  def test_parse_definition_files_raises_error_if_excluded_region_is_not_a_descendant
    files = ['test/data/test_excluded_regions_not_descendant_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})

    error = assert_raises ArgumentError do
      @generator.parse_definition_files(files)
    end

    assert_match(/custom_other_hi/, error.message)
  end

  def test_parse_definition_files_raises_error_if_excluded_region_is_a_listed_region
    files = ['test/data/test_excluded_regions_self_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})

    assert_raises ArgumentError do
      @generator.parse_definition_files(files)
    end
  end

  def test_generate_definition_source_emits_excluded_regions_when_present
    files = ['test/data/test_excluded_regions_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})
    @test_parser.expects(:call).with(nil).returns([])
    @test_source_generator.expects(:call).returns('')

    @module_source_generator.expects(:call).with(
      "test",
      files,
      [:custom_excl, :custom_excl_hi, :custom_excl_ca],
      ["      6 => [{:mday => 19, :name => \"Parent Day\", :regions => [:custom_excl], :excluded_regions => [:custom_excl_hi]},\n            {:mday => 11, :name => \"Island Day\", :regions => [:custom_excl_hi]},\n            {:mday => 12, :name => \"Valley Day\", :regions => [:custom_excl_ca]}]"],
      "",
    ).returns("module source")

    regions, rules_by_month, custom_methods, tests = @generator.parse_definition_files(files)
    module_src = @generator.generate_definition_source("test", files, regions, rules_by_month, custom_methods, tests)[0]

    assert_equal "module source", module_src
  end

  def test_generate_definition_source_emits_names_and_functions_as_plain_string_literals
    files = ['test/data/test_hostile_name_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})
    @custom_methods_repository.stubs(:find).with('to_monday_if_weekend(date)').returns(->(date) {})
    @test_parser.expects(:call).with(nil).returns([])
    @test_source_generator.expects(:call).returns('')

    month_strings = nil
    @module_source_generator.expects(:call).with { |_, _, _, strings, _| month_strings = strings }.returns("module source")

    regions, rules_by_month, custom_methods, tests = @generator.parse_definition_files(files)
    @generator.generate_definition_source("test", files, regions, rules_by_month, custom_methods, tests)

    assert_equal(
      "      1 => [{:mday => 2, :function => \"to_monday_if_weekend(date)\", :function_arguments => [:date], :name => \"Day \\\#{1 + 1} \\\"quoted\\\" \\\\ back\", :regions => [:custom_hostile]}]",
      month_strings.first,
    )
  end

  def test_generate_definition_source_raises_error_for_unsafe_values
    {
      'test/data/test_hostile_mday_defs.yaml' => /mday must be an integer, received: "3, :x => 1"/,
      'test/data/test_hostile_week_defs.yaml' => /week must be an integer, received: "1, :x => 1"/,
      'test/data/test_hostile_region_defs.yaml' => /region must only contain lowercase letters, digits and underscores, received: :"custom_hostile\], :x => \[1"/,
      'test/data/test_hostile_type_defs.yaml' => /type must only contain lowercase letters, digits and underscores, received: "informal, :x => 1"/,
      'test/data/test_hostile_year_range_defs.yaml' => /year_ranges must contain only integers, received: "2020, :x => 1"/,
    }.each do |file, message|
      @custom_method_parser.expects(:call).with(nil).returns({})
      @test_parser.expects(:call).with(nil).returns([])

      regions, rules_by_month, custom_methods, tests = @generator.parse_definition_files([file])
      error = assert_raises(ArgumentError) do
        @generator.generate_definition_source("test", [file], regions, rules_by_month, custom_methods, tests)
      end

      assert_match(message, error.message, file)
    end
  end

  def test_parse_definition_files_correctly_parse_custom_methods
    files = ['test/data/test_single_custom_holiday_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})

    @test_parser.expects(:call).with([{'given' => {'date' => '2013-06-20', 'regions' => ['custom_single_file']}, 'expect' => {'name' => 'Company Founding'}}]).returns(['parsed tests'])

    custom_methods = @generator.parse_definition_files(files)[2]

    expected_custom_methods = {}
    assert_equal expected_custom_methods, custom_methods
  end

  def test_parse_definition_files_correctly_parse_tests
    files = ['test/data/test_single_custom_holiday_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})

    @test_parser.expects(:call).with([{'given' => {'date' => '2013-06-20', 'regions' => ['custom_single_file']}, 'expect' => {'name' => 'Company Founding'}}]).returns(['parsed tests'])

    parsed_tests = @generator.parse_definition_files(files)[3]

    assert_equal ["parsed tests"], parsed_tests
  end

  def test_parse_definition_files_correctly_parse_region_names
    files = ['test/data/test_region_names_one_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})
    @test_parser.stubs(:call).returns([])

    region_names = @generator.parse_definition_files(files)[4]

    expected_region_names = {
      :region_names_one     => 'Region Names One',
      :region_names_one_sub => 'Region Names One Sub',
    }

    assert_equal expected_region_names, region_names
  end

  def test_parse_definition_files_merges_region_names_across_multiple_files
    files = ['test/data/test_region_names_one_defs.yaml', 'test/data/test_region_names_two_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).twice.returns({})
    @test_parser.stubs(:call).returns([])

    region_names = @generator.parse_definition_files(files)[4]

    expected_region_names = {
      :region_names_one     => 'Region Names One',
      :region_names_one_sub => 'Region Names One Sub',
      :region_names_two     => 'Region Names Two',
    }

    assert_equal expected_region_names, region_names
  end

  def test_parse_definition_files_returns_empty_region_names_when_absent
    files = ['test/data/test_single_custom_holiday_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})
    @test_parser.stubs(:call).returns([])

    region_names = @generator.parse_definition_files(files)[4]

    assert_equal({}, region_names)
  end

  def test_generate_definition_source_correctly_generate_module_src
    files = ['test/data/test_single_custom_holiday_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})

    @test_parser.expects(:call).with([{'given' => {'date' => '2013-06-20', 'regions' => ['custom_single_file']}, 'expect' => {'name' => 'Company Founding'}}]).returns(['parsed tests'])

    @module_source_generator.expects(:call).with("test", ["test/data/test_single_custom_holiday_defs.yaml"], [:custom_single_file], ["      6 => [{:mday => 20, :name => \"Company Founding\", :regions => [:custom_single_file]}]"], "").returns("module source")
    @test_source_generator.expects(:call).with('test', ['test/data/test_single_custom_holiday_defs.yaml'], ['parsed tests']).returns("test source")

    regions, rules_by_month, custom_methods, tests = @generator.parse_definition_files(files)
    module_src = @generator.generate_definition_source("test", files, regions, rules_by_month, custom_methods, tests)[0]

    expected_module_src = "module source"

    assert_equal expected_module_src, module_src
  end

  def test_generate_definition_source_correctly_generate_test_src
    files = ['test/data/test_single_custom_holiday_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})

    @test_parser.expects(:call).with([{'given' => {'date' => '2013-06-20', 'regions' => ['custom_single_file']}, 'expect' => {'name' => 'Company Founding'}}]).returns(['parsed tests'])

    @module_source_generator.expects(:call).returns("module_source")

    @test_source_generator.expects(:call).with('test', ['test/data/test_single_custom_holiday_defs.yaml'], ['parsed tests']).returns("test source")

    regions, rules_by_month, custom_methods, tests = @generator.parse_definition_files(files)
    test_src = @generator.generate_definition_source("test", files, regions, rules_by_month, custom_methods, tests)[1]

    assert_equal 'test source', test_src
  end

  def test_parse_definitions_files_correctly_parse_year_range_by_month
    files = ['test/data/test_custom_year_range_holiday_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})

    @test_parser.expects(:call).with([{'given' => {'date' => '2017-01-01', 'regions' => ['custom_year_range_file']}, 'expect' => {'name' => 'after_year'}}]).returns(['parsed tests'])

    rules_by_month = @generator.parse_definition_files(files)[1]

    expected_rules_by_month = {
      6 => [
        {
          :name => "after_year",
          :regions => [:custom_year_range_file],
          :mday => 1,
          :year_ranges => {:from => 2016}
        },
        {
          :name => "before_year",
          :regions => [:custom_year_range_file],
          :mday => 2,
          :year_ranges => {:until => 2017}
        },
        {
          :name => "between_year",
          :regions => [:custom_year_range_file],
          :mday => 3,
          :year_ranges => {:between => 2016..2018 }
        },
        {
          :name => "limited_year",
          :regions => [:custom_year_range_file],
          :mday => 4,
          :year_ranges => {:limited => [2016,2018,2019]}
        }
      ]
    }

    assert_equal expected_rules_by_month, rules_by_month
  end

  def test_generate_definition_source_correctly_generate_yearrange_test_src
    files = ['test/data/test_custom_year_range_holiday_defs.yaml']
    @custom_method_parser.expects(:call).with(nil).returns({})

    @test_parser.expects(:call).with([{'given' => {'date' => '2017-01-01', 'regions' => ['custom_year_range_file']}, 'expect' => {'name' => 'after_year'}}]).returns(['parsed tests'])

    @test_source_generator.expects(:call).with('test', ['test/data/test_custom_year_range_holiday_defs.yaml'], ['parsed tests']).returns('test source')

    @module_source_generator.expects(:call).with("test", ["test/data/test_custom_year_range_holiday_defs.yaml"], [:custom_year_range_file], ["      6 => [{:mday => 1, :year_ranges => { :from => 2016 },:name => \"after_year\", :regions => [:custom_year_range_file]},\n            {:mday => 2, :year_ranges => { :until => 2017 },:name => \"before_year\", :regions => [:custom_year_range_file]},\n            {:mday => 3, :year_ranges => { :between => 2016..2018 },:name => \"between_year\", :regions => [:custom_year_range_file]},\n            {:mday => 4, :year_ranges => { :limited => [2016, 2018, 2019] },:name => \"limited_year\", :regions => [:custom_year_range_file]}]"], "").returns('module_source')

    regions, rules_by_month, custom_methods, tests = @generator.parse_definition_files(files)
    module_src = @generator.generate_definition_source("test", files, regions, rules_by_month, custom_methods, tests)[0]
    expected_module_src = "module_source"

    assert_equal expected_module_src, module_src
  end

  def test_generate_definition_source_correctly_generate_module_src_with_custom_methods
    files = ['test/data/test_single_custom_holiday_with_custom_procs.yaml']

    @custom_method_parser.expects(:call).with(equals({'custom_method' => {'arguments' => 'year, month', 'source' => "d = Date.civil(year, month, 1)\nd + 2\n"}})).returns({"custom_method(year, month)" => @parsed_custom_method})
    @custom_methods_repository.expects(:find).twice.with('custom_method(year, month)').returns(nil)
    @custom_method_source_decorator.expects(:call).once.with(@parsed_custom_method).returns("\"custom_method(year, month)\" => Proc.new { |year, month|\nsource_stuff\n}")

    @test_parser.expects(:call).with([{'given' => {'date' => '2013-06-20', 'regions' => ['custom_single_file']}, 'expect' => {'name' => 'Company Founding'}}, {'given' => {'date' => '2015-01-01', 'regions' => ['custom_single_file']}, 'expect' => {'name' => 'Custom Holiday'}}]).returns(['parsed tests'])

    @module_source_generator.expects(:call).with("test", ["test/data/test_single_custom_holiday_with_custom_procs.yaml"], [:custom_single_file], ["      0 => [{:function => \"custom_method(year, month)\", :function_arguments => [:year, :month], :function_modifier => 5, :name => \"Custom Holiday\", :regions => [:custom_single_file]}]", "      6 => [{:mday => 20, :name => \"Company Founding\", :regions => [:custom_single_file]}]"], "\"custom_method(year, month)\" => Proc.new { |year, month|\nsource_stuff\n},\n\n").returns("module source")
    @test_source_generator.expects(:call).with('test', ['test/data/test_single_custom_holiday_with_custom_procs.yaml'], ['parsed tests']).returns('test source')

    regions, rules_by_month, custom_methods, tests = @generator.parse_definition_files(files)
    module_src = @generator.generate_definition_source("test", files, regions, rules_by_month, custom_methods, tests)[0]

    expected_module_src = "module source"

    assert_equal expected_module_src, module_src
  end

  def test_generate_definition_source_correctly_generate_test_src_with_custom_methods
    files = ['test/data/test_single_custom_holiday_with_custom_procs.yaml']

    @custom_method_parser.expects(:call).with(equals({'custom_method' => {'arguments' => 'year, month', 'source' => "d = Date.civil(year, month, 1)\nd + 2\n"}})).returns({"custom_method(year, month)" => @parsed_custom_method})
    @custom_methods_repository.expects(:find).twice.with('custom_method(year, month)').returns(nil)
    @custom_method_source_decorator.expects(:call).once.with(@parsed_custom_method).returns("\"custom_method(year, month)\" => Proc.new { |year, month|\nsource_stuff\n}")

    @test_parser.expects(:call).with([{'given' => {'date' => '2013-06-20', 'regions' => ['custom_single_file']}, 'expect' => {'name' => 'Company Founding'}}, {'given' => {'date' => '2015-01-01', 'regions' => ['custom_single_file']}, 'expect' => {'name' => 'Custom Holiday'}}]).returns(['parsed tests'])

    @module_source_generator.expects(:call).returns("module_source")
    @test_source_generator.expects(:call).with('test', ['test/data/test_single_custom_holiday_with_custom_procs.yaml'], ['parsed tests']).returns('test source')

    regions, rules_by_month, custom_methods, tests = @generator.parse_definition_files(files)
    test_src = @generator.generate_definition_source("test", files, regions, rules_by_month, custom_methods, tests)[1]

    assert_equal 'test source', test_src
  end
end
