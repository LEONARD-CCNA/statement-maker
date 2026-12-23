# frozen_string_literal: true

module StatementMaker
  # Amounts are whole cents. Nothing here ever becomes a float.
  module Money
    module_function

    def parse(value, what = "amount")
      text = value.to_s.delete(", ")
      return 0 if text.empty?
      raise Error, "\"#{value}\" is not a valid #{what}." unless text.match?(/\A\d+(\.\d{1,2})?\z/)

      whole, cents = text.split(".")
      (whole.to_i * 100) + (cents || "0").ljust(2, "0").to_i
    end

    # Accountants put negatives in brackets.
    def format(cents, brackets: true)
      whole, part = cents.abs.divmod(100)
      text = whole.to_s.reverse.scan(/\d{1,3}/).join(",").reverse
      text += Kernel.format(".%02d", part) unless part.zero?
      return text unless cents.negative?

      brackets ? "(#{text})" : "-#{text}"
    end

    # A percentage such as "12.5" as a whole number of ten-thousandths, so 12.5% is 1250.
    def percent(value, what = "percentage")
      text = value.to_s.delete("% ")
      raise Error, "\"#{value}\" is not a valid #{what}." unless text.match?(/\A\d+(\.\d{1,2})?\z/)

      parse(text)
    end

    # cents × rate, rounded half up.
    def share(cents, rate, months: 12)
      ((cents * rate * months) + 60_000) / 120_000
    end
  end
end
