# frozen_string_literal: true

require "csv"

module StatementMaker
  Account = Struct.new(:name, :category, :balance) do # balance in cents, debit positive
    def debit = [balance, 0].max
    def credit = [-balance, 0].max
  end

  class TrialBalance
    # Each category, and the side its balance normally sits on.
    CATEGORIES = {
      "sales" => :credit, "returns inwards" => :debit,
      "opening inventory" => :debit, "purchases" => :debit, "returns outwards" => :credit,
      "carriage inwards" => :debit, "closing inventory" => :credit, "inventory lost" => :credit,
      "other income" => :credit, "expense" => :debit,
      "non-current asset" => :debit, "accumulated depreciation" => :credit,
      "inventory" => :debit, "receivables" => :debit, "allowance for doubtful debts" => :credit,
      "current asset" => :debit, "bank" => :debit,
      "capital" => :credit, "drawings" => :debit,
      "non-current liability" => :credit, "current liability" => :credit
    }.freeze

    # These come out of the year-end adjustments, so they can't be in the opening trial balance.
    MADE_LATER = ["closing inventory", "inventory lost", "inventory"].freeze

    attr_reader :accounts

    def self.read(path)
      parse(File.read(path, encoding: "bom|utf-8"))
    rescue Errno::ENOENT
      raise Error, "There is no file #{path}."
    end

    def self.parse(csv)
      rows = CSV.parse(csv, headers: true, skip_blanks: true, header_converters: ->(h) { h.to_s.strip.downcase })
      missing = %w[account category debit credit] - rows.headers.compact
      raise Error, "The trial balance needs the columns account, category, debit and credit." if missing.any?

      new(rows.map.with_index(2) { |row, line| account(row, line) })
    rescue CSV::MalformedCSVError => e
      raise Error, "The trial balance is not a valid CSV file: #{e.message}"
    end

    def self.account(row, line)
      name = row["account"].to_s.strip
      category = row["category"].to_s.strip.downcase
      raise Error, "Line #{line} has no account name." if name.empty?
      unless CATEGORIES.key?(category) && !MADE_LATER.include?(category)
        raise Error, "Line #{line}: \"#{category}\" is not a category. Use one of: #{(CATEGORIES.keys - MADE_LATER).join(", ")}."
      end

      debit = Money.parse(row["debit"], "debit on line #{line}")
      credit = Money.parse(row["credit"], "credit on line #{line}")
      raise Error, "Line #{line}: #{name} has both a debit and a credit." if debit.positive? && credit.positive?

      Account.new(name, category, debit - credit)
    end
    private_class_method :account

    def initialize(accounts)
      twice = accounts.map { |a| a.name.downcase }.tally.find { |_, n| n > 1 }
      raise Error, "The account \"#{twice.first}\" appears more than once." if twice

      @accounts = accounts
    end

    def debits = accounts.sum(&:debit)
    def credits = accounts.sum(&:credit)
    def balanced? = debits == credits

    def [](name) = accounts.find { |a| a.name.casecmp?(name.to_s.strip) }

    def fetch(name) = self[name] || raise(Error, "There is no account called \"#{name}\" in the trial balance.")

    def find_or_add(name, category)
      account = self[name]
      if account.nil?
        accounts << (account = Account.new(name, category, 0))
      elsif account.category != category
        raise Error, "\"#{name}\" is already in the trial balance as #{account.category}, not #{category}."
      end
      account
    end

    def total(category) = accounts.select { |a| a.category == category }.sum(&:balance)

    def copy = self.class.new(accounts.map(&:dup))
  end
end
