# frozen_string_literal: true

require "yaml"

module StatementMaker
  # One working note: what was adjusted, how the figure was reached, and the double entry it made.
  Note = Struct.new(:number, :title, :working, :postings)

  # Applies the year-end adjustments to a trial balance. Every one is posted as a balanced double entry.
  class Adjustments
    KINDS = {
      "closing inventory" => %w[amount],
      "accrued expense" => %w[account amount],
      "prepaid expense" => %w[account amount],
      "accrued income" => %w[account amount],
      "income received in advance" => %w[account amount],
      "depreciation" => %w[asset rate],
      "write off debt" => %w[amount],
      "allowance for doubtful debts" => %w[percent],
      "inventory lost" => %w[cost],
      "goods taken by owner" => %w[cost],
      "journal" => %w[debit credit amount]
    }.freeze
    OPTIONAL = {
      "depreciation" => %w[method months residual], "inventory lost" => %w[insurance reason], "journal" => %w[reason],
      "write off debt" => %w[customer]
    }.freeze

    attr_reader :notes, :trial_balance

    def self.read(path)
      data = YAML.safe_load_file(path) || {}
      raise Error, "#{path} should hold a business name, a year end and a list of adjustments." unless data.is_a?(Hash)

      data
    rescue Errno::ENOENT
      raise Error, "There is no file #{path}."
    rescue Psych::Exception => e
      raise Error, "#{path} is not valid YAML: #{e.message}"
    end

    def initialize(trial_balance, list)
      raise Error, "The trial balance is out by #{Money.format(trial_balance.debits - trial_balance.credits)}." unless trial_balance.balanced?

      @trial_balance = trial_balance.copy
      @notes = []
      in_order(Array(list)).each { |item| apply(item) }
    end

    private

    # A debt has to be written off before the allowance is worked out on what is left.
    def in_order(list)
      list.sort_by.with_index { |item, i| [item.is_a?(Hash) && item["kind"] == "allowance for doubtful debts" ? 1 : 0, i] }
    end

    def apply(item)
      kind = item["kind"].to_s.strip.downcase if item.is_a?(Hash)
      raise Error, "\"#{kind}\" is not an adjustment. Use one of: #{KINDS.keys.join(", ")}." unless KINDS.key?(kind)

      missing = KINDS[kind].reject { |k| item.key?(k) }
      raise Error, "The adjustment \"#{kind}\" needs: #{missing.join(", ")}." if missing.any?

      extra = item.keys - ["kind"] - KINDS[kind] - OPTIONAL.fetch(kind, [])
      raise Error, "The adjustment \"#{kind}\" does not use: #{extra.join(", ")}." if extra.any?

      public_send_private(kind.tr(" ", "_"), item)
    end

    def public_send_private(name, item) = send(:"adjust_#{name}", item)

    # Posts debit and credit, and keeps the note.
    def post(title, working, *entries)
      entries = entries.reject { |_, amount| amount.zero? }
      raise Error, "#{title}: the entry does not balance." unless entries.sum { |_, amount| amount }.zero?

      entries.each { |account, amount| account.balance += amount }
      notes << Note.new(notes.length + 1, title, working, entries.map { |account, amount| [account.name, amount] })
    end

    def account(name, category) = trial_balance.find_or_add(name, category)

    def named(item, *categories)
      found = trial_balance.fetch(item["account"])
      return found if categories.include?(found.category)

      raise Error, "\"#{found.name}\" is #{found.category}, but this adjustment needs #{categories.join(" or ")}."
    end

    def adjust_closing_inventory(item)
      raise Error, "There can only be one closing inventory." if trial_balance["Closing inventory"]

      amount = Money.parse(item["amount"])
      post("Closing inventory", "Goods in hand at the year end",
           [account("Inventory", "inventory"), amount], [account("Closing inventory", "closing inventory"), -amount])
    end

    def adjust_accrued_expense(item)
      expense = named(item, "expense", "carriage inwards", "purchases")
      amount = Money.parse(item["amount"])
      post("#{expense.name} owing", "#{Money.format(expense.balance)} + #{Money.format(amount)} still to pay",
           [expense, amount], [account("Accrued #{expense.name.downcase}", "current liability"), -amount])
    end

    def adjust_prepaid_expense(item)
      expense = named(item, "expense")
      amount = Money.parse(item["amount"])
      raise Error, "#{expense.name}: more is prepaid than was paid." if amount > expense.balance

      post("#{expense.name} prepaid", "#{Money.format(expense.balance)} - #{Money.format(amount)} for next year",
           [account("Prepaid #{expense.name.downcase}", "current asset"), amount], [expense, -amount])
    end

    def adjust_accrued_income(item)
      income = named(item, "other income")
      amount = Money.parse(item["amount"])
      post("#{income.name} receivable", "#{Money.format(-income.balance)} + #{Money.format(amount)} earned but not received",
           [account("#{income.name} receivable", "current asset"), amount], [income, -amount])
    end

    def adjust_income_received_in_advance(item)
      income = named(item, "other income")
      amount = Money.parse(item["amount"])
      raise Error, "#{income.name}: more is in advance than was received." if amount > -income.balance

      post("#{income.name} in advance", "#{Money.format(-income.balance)} - #{Money.format(amount)} for next year",
           [income, amount], [account("#{income.name} in advance", "current liability"), -amount])
    end

    def adjust_depreciation(item)
      asset = trial_balance.fetch(item["asset"])
      raise Error, "\"#{asset.name}\" is #{asset.category}, not a non-current asset." unless asset.category == "non-current asset"

      so_far = account("Accumulated depreciation: #{asset.name.downcase}", "accumulated depreciation")
      method = item.fetch("method", "straight line").to_s.downcase
      rate = Money.percent(item["rate"], "depreciation rate")
      months = Integer(item.fetch("months", 12), exception: false)
      raise Error, "Months of depreciation must be from 1 to 12." unless months&.between?(1, 12)

      residual = Money.parse(item["residual"])
      base, how = depreciable(method, asset, so_far, residual)
      charge = [Money.share(base, rate, months: months), asset.balance + so_far.balance - residual].min
      charge = [charge, 0].max
      time = months == 12 ? "" : " × #{months}/12"
      post("Depreciation of #{asset.name.downcase}", "#{Money.format(rate)}% × #{how}#{time}",
           [account("Depreciation: #{asset.name.downcase}", "expense"), charge], [so_far, -charge])
    end

    def depreciable(method, asset, so_far, residual)
      case method
      when "straight line"
        left_over = residual.zero? ? "" : " - #{Money.format(residual)} residual value"
        [asset.balance - residual, "cost of #{Money.format(asset.balance)}#{left_over}"]
      when "reducing balance"
        book = asset.balance + so_far.balance
        [book, "book value of #{Money.format(book)}"]
      else
        raise Error, "Depreciation method must be \"straight line\" or \"reducing balance\"."
      end
    end

    def receivables
      trial_balance.accounts.find { |a| a.category == "receivables" } || raise(Error, "There are no receivables in the trial balance.")
    end

    def adjust_write_off_debt(item)
      amount = Money.parse(item["amount"])
      owed = receivables
      raise Error, "The debt written off is more than all receivables." if amount > owed.balance

      who = item["customer"] ? "#{item["customer"]} will not pay" : "Debt that will not be paid"
      post("Bad debt written off", who, [account("Bad debts", "expense"), amount], [owed, -amount])
    end

    def adjust_allowance_for_doubtful_debts(item)
      rate = Money.percent(item["percent"])
      owed = receivables.balance
      allowance = trial_balance.accounts.find { |a| a.category == "allowance for doubtful debts" } ||
                  account("Allowance for doubtful debts", "allowance for doubtful debts")
      needed = Money.share(owed, rate)
      change = needed + allowance.balance
      working = "#{Money.format(rate)}% × #{Money.format(owed)} = #{Money.format(needed)}, against #{Money.format(-allowance.balance)} already held"
      other = if change.negative?
                account("Decrease in allowance for doubtful debts", "other income")
              else
                account("Increase in allowance for doubtful debts", "expense")
              end
      post("Allowance for doubtful debts", working, [other, change], [allowance, -change])
    end

    def adjust_inventory_lost(item)
      cost = Money.parse(item["cost"])
      claim = Money.parse(item["insurance"])
      raise Error, "The insurance claim is more than the goods cost." if claim > cost

      reason = item.fetch("reason", "loss").to_s
      post("Goods lost to #{reason}", "Cost #{Money.format(cost)}, of which insurance pays #{Money.format(claim)}",
           [account("Loss from #{reason}", "expense"), cost - claim],
           [account("Insurance claim receivable", "current asset"), claim],
           [account("Goods lost to #{reason}", "inventory lost"), -cost])
    end

    def adjust_goods_taken_by_owner(item)
      cost = Money.parse(item["cost"])
      purchases = trial_balance.accounts.find { |a| a.category == "purchases" } || raise(Error, "There are no purchases in the trial balance.")
      drawings = trial_balance.accounts.find { |a| a.category == "drawings" } || account("Drawings", "drawings")
      post("Goods taken by the owner", "At cost", [drawings, cost], [purchases, -cost])
    end

    def adjust_journal(item)
      amount = Money.parse(item["amount"])
      post(item.fetch("reason", "Correction"), "Direct entry",
           [trial_balance.fetch(item["debit"]), amount], [trial_balance.fetch(item["credit"]), -amount])
    end
  end
end
