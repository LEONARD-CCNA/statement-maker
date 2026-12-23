# frozen_string_literal: true

module StatementMaker
  # A line in a statement. style is :item, :subtotal, :total or :heading.
  Line = Struct.new(:label, :amount, :style)

  # Builds the income statement and the statement of financial position from an adjusted trial balance.
  class Statements
    attr_reader :business, :year_end, :notes, :gross_profit, :net_profit, :total_assets, :total_funding

    def initialize(adjustments, business:, year_end:)
      @tb = adjustments.trial_balance
      @notes = adjustments.notes
      @business = business
      @year_end = year_end
      income_statement
      financial_position
    end

    def income_statement
      @income_statement ||= begin
        net_sales = credit("sales") - debit("returns inwards")
        purchases = debit("purchases") - credit("returns outwards")
        available = debit("opening inventory") + purchases + debit("carriage inwards")
        cost = available - credit("closing inventory") - credit("inventory lost")
        @gross_profit = net_sales - cost
        other = credit("other income")
        expenses = debit("expense")
        @net_profit = gross_profit + other - expenses

        lines = [heading("Revenue"), *items("sales", -1), *items("returns inwards", -1), subtotal("Net sales", net_sales),
                 heading("Cost of sales"), *items("opening inventory"), *items("purchases"), *items("returns outwards"),
                 *items("carriage inwards"), subtotal("Cost of goods available for sale", available),
                 *items("closing inventory"), *items("inventory lost"),
                 subtotal("Cost of sales", cost), total(gross_profit.negative? ? "Gross loss" : "Gross profit", gross_profit)]
        lines.push(heading("Other income"), *items("other income", -1)) if items("other income").any?
        lines.push(heading("Expenses"), *items("expense"), subtotal("Total expenses", expenses))
        lines << total(net_profit.negative? ? "Net loss for the year" : "Net profit for the year", net_profit)
      end
    end

    def financial_position
      @financial_position ||= begin
        overdraft = [-debit("bank"), 0].max
        long_assets = debit("non-current asset") - credit("accumulated depreciation")
        current_assets = debit("inventory") + debit("receivables") - credit("allowance for doubtful debts") +
                         debit("current asset") + debit("bank") + overdraft
        capital = credit("capital") + net_profit - debit("drawings")
        current = credit("current liability") + overdraft
        @total_assets = long_assets + current_assets
        @total_funding = capital + credit("non-current liability") + current

        lines = [heading("Non-current assets"), *items("non-current asset").flat_map { |l| [l, *depreciation_of(l)] },
                 subtotal("Total non-current assets", long_assets),
                 heading("Current assets"), *items("inventory"), *items("receivables"), *items("allowance for doubtful debts"),
                 *items("current asset"), *(overdraft.zero? ? items("bank") : []), subtotal("Total current assets", current_assets),
                 total("Total assets", total_assets),
                 heading("Capital"), *items("capital", -1), Line.new(net_profit.negative? ? "Net loss" : "Net profit", net_profit, :item),
                 *items("drawings", -1), subtotal("Capital at the year end", capital)]
        lines.push(heading("Non-current liabilities"), *items("non-current liability", -1)) if items("non-current liability").any?
        lines.push(heading("Current liabilities"), *items("current liability", -1),
                   *(overdraft.zero? ? [] : [Line.new("Bank overdraft", overdraft, :item)]), subtotal("Total current liabilities", current))
        lines << total("Total capital and liabilities", total_funding)
      end
    end

    # Ratios people ask for first. Each is nil when it can't be worked out.
    def ratios
      sales = credit("sales") - debit("returns inwards")
      current_liabilities = credit("current liability") + [-debit("bank"), 0].max
      current_assets = debit("inventory") + debit("receivables") - credit("allowance for doubtful debts") + debit("current asset") + [debit("bank"), 0].max
      {
        "Gross margin" => percent(gross_profit, sales),
        "Net margin" => percent(net_profit, sales),
        "Current ratio" => times(current_assets, current_liabilities),
        "Quick ratio" => times(current_assets - debit("inventory"), current_liabilities)
      }
    end

    private

    def debit(category) = @tb.total(category)
    def credit(category) = -@tb.total(category)

    def items(category, sign = 1)
      @tb.accounts.select { |a| a.category == category && !a.balance.zero? }.map { |a| Line.new(a.name, a.balance * sign, :item) }
    end

    # Shows each asset's depreciation straight after it, when the names match up.
    def depreciation_of(line)
      items("accumulated depreciation").select { |d| d.label.downcase.end_with?(line.label.downcase) }
    end

    def heading(text) = Line.new(text, nil, :heading)
    def subtotal(text, amount) = Line.new(text, amount, :subtotal)
    def total(text, amount) = Line.new(text, amount, :total)

    def percent(part, whole) = whole.positive? ? Kernel.format("%.1f%%", 100.0 * part / whole) : nil
    def times(part, whole) = whole.positive? ? Kernel.format("%.2f", part.fdiv(whole)) : nil
  end
end
