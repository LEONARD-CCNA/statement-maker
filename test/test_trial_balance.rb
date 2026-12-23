# frozen_string_literal: true

require_relative "helper"

class TestTrialBalance < Minitest::Test
  include Helper

  def test_reads_a_csv
    tb = TrialBalance.parse("Account,Category,Debit,Credit\nBank,bank,\"1,250.50\",\nCapital,capital,,1250.5\n")
    assert_equal [125_050, -125_050], tb.accounts.map(&:balance)
    assert_predicate tb, :balanced?
  end

  def test_names_the_line_that_is_wrong
    problem(/Line 3: "bnk" is not a category/) { TrialBalance.parse("account,category,debit,credit\nA,capital,,1\nB,bnk,1,\n") }
    problem(/Line 2: Bank has both/) { TrialBalance.parse("account,category,debit,credit\nBank,bank,1,1\n") }
    problem(/debit on line 2/) { TrialBalance.parse("account,category,debit,credit\nBank,bank,ten,\n") }
    problem(/appears more than once/) { TrialBalance.parse("account,category,debit,credit\nBank,bank,1,\nbank,bank,1,\n") }
    problem(/needs the columns/) { TrialBalance.parse("name,amount\nBank,1\n") }
  end

  def test_closing_inventory_belongs_in_the_adjustments
    problem(/not a category/) { TrialBalance.parse("account,category,debit,credit\nStock,inventory,5,\n") }
  end

  def test_the_doctor_spots_a_balance_on_the_wrong_side
    findings = Doctor.new(trial_balance("Rent" => ["expense", -120_000_00])).findings
    assert(findings.any? { |f| f.include?("Rent (120,000) is exactly half") })
    assert(findings.any? { |f| f.include?("normally a debit balance") })
  end

  def test_the_doctor_spots_swapped_digits
    findings = Doctor.new(trial_balance("Purchases" => ["purchases", 50_000_00])).findings
    assert(findings.any? { |f| f.include?("two digits were swapped. Check Purchases") }, findings.inspect)
  end

  def test_a_good_trial_balance_gets_a_clean_bill
    assert_empty Doctor.new(trial_balance).findings
  end

  def test_an_overdraft_is_not_a_mistake
    tb = trial_balance("Bank" => ["bank", -30_000_00], "Capital" => ["capital", -40_000_00])
    assert_empty Doctor.new(tb).findings
  end
end
