# frozen_string_literal: true

require_relative "helper"

class TestStatements < Minitest::Test
  include Helper

  def amount(lines, label) = lines.find { |l| l.label == label && l.amount }&.amount&./(100)

  def test_profit_is_worked_out_step_by_step
    s = statements({ "kind" => "closing inventory", "amount" => 80_000 })
    assert_equal 480_000, amount(s.income_statement, "Cost of sales")
    assert_equal 420_000, amount(s.income_statement, "Gross profit")
    assert_equal 320_000, amount(s.income_statement, "Net profit for the year")
    assert_equal 420_000, amount(s.financial_position, "Capital at the year end")
    assert_equal s.total_assets, s.total_funding
  end

  def test_a_loss_is_called_a_loss
    s = statements(tb: trial_balance("Rent" => ["expense", 720_000_00], "Capital" => ["capital", -700_000_00]))
    assert_equal(-360_000, amount(s.income_statement, "Net loss for the year"))
  end

  def test_an_overdraft_is_a_liability
    s = statements(tb: trial_balance("Bank" => ["bank", -30_000_00], "Capital" => ["capital", -40_000_00]))
    assert_equal 30_000, amount(s.financial_position, "Bank overdraft")
    assert_nil amount(s.financial_position, "Bank")
    assert_equal s.total_assets, s.total_funding
  end

  def test_ratios
    r = statements({ "kind" => "closing inventory", "amount" => 80_000 }).ratios
    assert_equal ["46.7%", "35.6%", "4.00", "2.00"], r.values
  end

  # 300 random sets of adjustments: whatever is thrown at it, the statement of financial position has to balance.
  def test_the_position_always_balances
    random = Random.new(2025)
    300.times do
      list = [
        { "kind" => "closing inventory", "amount" => random.rand(200_000) },
        { "kind" => "accrued expense", "account" => "Rent", "amount" => "#{random.rand(50_000)}.#{random.rand(10..99)}" },
        { "kind" => "prepaid expense", "account" => "Rent", "amount" => random.rand(100_000) },
        { "kind" => "accrued income", "account" => "Commission", "amount" => random.rand(9000) },
        { "kind" => "depreciation", "asset" => "Van", "rate" => random.rand(100), "months" => random.rand(1..12),
          "method" => ["straight line", "reducing balance"].sample(random: random) },
        { "kind" => "write off debt", "amount" => random.rand(50_000) },
        { "kind" => "allowance for doubtful debts", "percent" => random.rand(20) },
        { "kind" => "inventory lost", "cost" => 5000, "insurance" => random.rand(5000) },
        { "kind" => "goods taken by owner", "cost" => random.rand(5000) }
      ].sample(random.rand(1..9), random: random)
      s = statements(*list)
      assert_equal s.total_assets, s.total_funding, list.inspect
    end
  end

  def test_every_format_carries_the_same_profit
    s = statements
    assert_includes TextReport.new(s).to_s, "240,000"
    assert_includes HtmlReport.new(s).to_s, "<td>240,000</td>"
    assert_includes HtmlReport.new(s).to_s, "Test &amp; Co"
    assert_includes CsvReport.new(s).to_s, "income statement,Net profit for the year,240000.00,total"
  end
end
