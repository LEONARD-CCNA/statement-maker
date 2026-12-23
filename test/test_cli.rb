# frozen_string_literal: true

require_relative "helper"

class TestCLI < Minitest::Test
  include Helper

  EXAMPLES = File.expand_path("../examples", __dir__)

  def run_cli(*args)
    out = StringIO.new
    err = StringIO.new
    [CLI.run(args, out: out, err: err), out.string, err.string]
  end

  def test_the_examples_work
    code, out, = run_cli("make", "#{EXAMPLES}/trial_balance.csv", "#{EXAMPLES}/adjustments.yml")
    assert_equal 0, code
    assert_match(/Net profit for the year +565,550/, out)
    assert_equal 2, out.scan("3,124,250").length
  end

  def test_the_file_name_picks_the_format
    Dir.mktmpdir do |dir|
      run_cli("make", "#{EXAMPLES}/trial_balance.csv", "#{EXAMPLES}/adjustments.yml", "-o", "#{dir}/out.html")
      assert File.read("#{dir}/out.html").start_with?("<!doctype html>")
    end
  end

  def test_check_says_what_may_be_wrong
    assert_equal 0, run_cli("check", "#{EXAMPLES}/trial_balance.csv").first
    code, out, = run_cli("check", "#{EXAMPLES}/does_not_balance.csv")
    assert_equal 2, code
    assert_includes out, "out by 18,000"
  end

  def test_problems_go_to_the_error_stream
    code, _, err = run_cli("make", "nothing.csv", "#{EXAMPLES}/adjustments.yml")
    assert_equal [1, "There is no file nothing.csv.\n"], [code, err]
    assert_equal 1, run_cli("make", "x", "--nonsense").first
    assert_equal 1, run_cli("make").first
  end
end
