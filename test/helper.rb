# frozen_string_literal: true

require "minitest/autorun"
require "stringio"
require "tmpdir"
require_relative "../lib/statement_maker"

module Helper
  include StatementMaker

  SMALL = {
    "Sales" => ["sales", -900_000_00], "Purchases" => ["purchases", 500_000_00], "Opening inventory" => ["opening inventory", 60_000_00],
    "Rent" => ["expense", 120_000_00], "Commission" => ["other income", -20_000_00],
    "Van" => ["non-current asset", 400_000_00], "Accumulated depreciation: van" => ["accumulated depreciation", -100_000_00],
    "Debtors" => ["receivables", 50_000_00], "Bank" => ["bank", 30_000_00],
    "Capital" => ["capital", -100_000_00], "Creditors" => ["current liability", -40_000_00]
  }.freeze

  def trial_balance(changes = {})
    TrialBalance.new(SMALL.merge(changes).map { |name, (category, balance)| Account.new(name, category, balance) })
  end

  def adjusted(*list, tb: trial_balance) = Adjustments.new(tb, list)

  def statements(*list, tb: trial_balance) = Statements.new(adjusted(*list, tb: tb), business: "Test & Co", year_end: "31 December 2025")

  def balance(adjustments, name) = adjustments.trial_balance.fetch(name).balance / 100

  def problem(pattern, &) = assert_match(pattern, assert_raises(StatementMaker::Error, &).message)
end
