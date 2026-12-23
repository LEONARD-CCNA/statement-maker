# frozen_string_literal: true

require_relative "helper"

class TestAdjustments < Minitest::Test
  include Helper

  def test_owing_and_prepaid_move_the_expense_opposite_ways
    a = adjusted({ "kind" => "accrued expense", "account" => "Rent", "amount" => 10_000 },
                 { "kind" => "prepaid expense", "account" => "Rent", "amount" => 25_000 })
    assert_equal [105_000, -10_000, 25_000], ["Rent", "Accrued rent", "Prepaid rent"].map { |n| balance(a, n) }
  end

  def test_income_owed_and_in_advance
    a = adjusted({ "kind" => "accrued income", "account" => "Commission", "amount" => 5000 },
                 { "kind" => "income received in advance", "account" => "Commission", "amount" => 8000 })
    assert_equal [-17_000, 5000, -8000], ["Commission", "Commission receivable", "Commission in advance"].map { |n| balance(a, n) }
  end

  def test_the_two_ways_to_depreciate
    straight = adjusted({ "kind" => "depreciation", "asset" => "Van", "rate" => 25 })
    assert_equal 100_000, balance(straight, "Depreciation: van")
    reducing = adjusted({ "kind" => "depreciation", "asset" => "Van", "rate" => 25, "method" => "reducing balance" })
    assert_equal 75_000, balance(reducing, "Depreciation: van")
    part = adjusted({ "kind" => "depreciation", "asset" => "Van", "rate" => "12.5", "months" => 3, "residual" => 40_000 })
    assert_equal 11_250, balance(part, "Depreciation: van")
  end

  def test_an_asset_is_never_depreciated_below_its_residual_value
    a = adjusted({ "kind" => "depreciation", "asset" => "Van", "rate" => 90, "residual" => 10_000 })
    assert_equal(-390_000, balance(a, "Accumulated depreciation: van"))
  end

  def test_debts_are_written_off_before_the_allowance_whatever_the_order
    a = adjusted({ "kind" => "allowance for doubtful debts", "percent" => 5 }, { "kind" => "write off debt", "amount" => 10_000 })
    assert_equal(-2000, balance(a, "Allowance for doubtful debts"))
    assert_equal 10_000, balance(a, "Bad debts")
  end

  def test_a_falling_allowance_is_income
    tb = trial_balance("Allowance" => ["allowance for doubtful debts", -600_000], "Capital" => ["capital", -94_000_00])
    a = adjusted({ "kind" => "allowance for doubtful debts", "percent" => 4 }, tb: tb)
    assert_equal [-2000, -4000], ["Allowance", "Decrease in allowance for doubtful debts"].map { |n| balance(a, n) }
  end

  def test_insured_and_uninsured_loss
    a = adjusted({ "kind" => "inventory lost", "reason" => "fire", "cost" => 12_000, "insurance" => 9000 })
    assert_equal [3000, 9000, -12_000], ["Loss from fire", "Insurance claim receivable", "Goods lost to fire"].map { |n| balance(a, n) }
    problem(/more than the goods cost/) { adjusted({ "kind" => "inventory lost", "cost" => 1, "insurance" => 2 }) }
  end

  def test_goods_taken_by_the_owner_are_drawings_not_a_cost
    a = adjusted({ "kind" => "goods taken by owner", "cost" => 9000 })
    assert_equal [491_000, 9000], %w[Purchases Drawings].map { |n| balance(a, n) }
  end

  def test_the_original_trial_balance_is_left_alone
    tb = trial_balance
    adjusted({ "kind" => "accrued expense", "account" => "Rent", "amount" => 10_000 }, tb: tb)
    assert_equal 120_000_00, tb.fetch("Rent").balance
  end

  def test_mistakes_are_explained
    problem(/is not an adjustment/) { adjusted({ "kind" => "magic" }) }
    problem(/needs: amount/) { adjusted({ "kind" => "accrued expense", "account" => "Rent" }) }
    problem(/does not use: ammount/) { adjusted({ "kind" => "closing inventory", "amount" => 1, "ammount" => 1 }) }
    problem(/no account called "Rnt"/) { adjusted({ "kind" => "accrued expense", "account" => "Rnt", "amount" => 1 }) }
    problem(/Van" is non-current asset/) { adjusted({ "kind" => "prepaid expense", "account" => "Van", "amount" => 1 }) }
    problem(/more is prepaid than was paid/) { adjusted({ "kind" => "prepaid expense", "account" => "Rent", "amount" => 999_999 }) }
    problem(/only be one closing/) { adjusted(*([{ "kind" => "closing inventory", "amount" => 1 }] * 2)) }
    problem(/out by 1/) { Adjustments.new(trial_balance("Bank" => ["bank", 30_001_00]), []) }
  end
end
