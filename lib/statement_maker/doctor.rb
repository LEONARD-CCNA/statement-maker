# frozen_string_literal: true

module StatementMaker
  # Looks at a trial balance that does not balance and suggests where the mistake may be, using the checks a
  # bookkeeper does by hand.
  class Doctor
    def initialize(trial_balance)
      @tb = trial_balance
    end

    def difference = @tb.debits - @tb.credits

    def findings
      odd_sides + (difference.zero? ? [] : wrong_side + left_out + swapped_digits)
    end

    private

    def odd_sides
      @tb.accounts.filter_map do |a|
        next if a.balance.zero? || a.category == "bank" # an overdraft is normal

        normal = TrialBalance::CATEGORIES[a.category]
        next if normal == (a.balance.positive? ? :debit : :credit)

        "#{a.name} is #{a.category}, which is normally a #{normal} balance, but it is on the other side."
      end
    end

    # Putting a balance on the wrong side moves the totals apart by twice the amount.
    def wrong_side
      side = difference.positive? ? :debit : :credit
      @tb.accounts.select { |a| a.public_send(side) * 2 == difference.abs }.map do |a|
        "#{a.name} (#{Money.format(a.balance.abs)}) is exactly half of the difference. It may be on the wrong side."
      end
    end

    def left_out
      ["If nothing is on the wrong side, look for a missing balance of #{Money.format(difference.abs)} " \
       "on the #{difference.positive? ? "credit" : "debit"} side."]
    end

    # Swapping two digits next to each other always changes a number by a multiple of 9.
    def swapped_digits
      return [] unless (difference % 9).zero?

      hits = @tb.accounts.select { |a| swaps(a.balance.abs).include?(difference.abs) }.map(&:name)
      message = "The difference divides by 9, which often means two digits were swapped"
      ["#{message}#{". Check #{hits.join(", ")}" unless hits.empty?}."]
    end

    def swaps(cents)
      digits = ["0", *cents.to_s.chars]
      (0...(digits.length - 1)).map do |i|
        swapped = digits.dup
        swapped[i], swapped[i + 1] = swapped[i + 1], swapped[i]
        (swapped.join.to_i - cents).abs
      end
    end
  end
end
