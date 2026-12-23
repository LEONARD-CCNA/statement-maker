# frozen_string_literal: true

module StatementMaker
  class TextReport
    WIDTH = 66
    def initialize(statements) = @s = statements

    def to_s
      parts = [
        statement("Income statement for the year ended #{@s.year_end}", @s.income_statement),
        statement("Statement of financial position at #{@s.year_end}", @s.financial_position)
      ]
      parts << notes if @s.notes.any?
      parts << ratios
      "#{parts.join("\n\n")}\n"
    end

    private

    def statement(title, lines)
      ["#{@s.business}\n#{title}\n#{"=" * WIDTH}", *lines.map { |l| line(l) }].join("\n")
    end

    def line(l)
      return "\n#{l.label}" if l.style == :heading

      text = row(l.style == :item ? "  #{l.label}" : l.label, Money.format(l.amount))
      case l.style
      when :item then text
      when :subtotal then "#{" " * (WIDTH - 16)}#{"-" * 16}\n#{text}"
      else "\n#{text}\n#{" " * (WIDTH - 16)}#{"=" * 16}"
      end
    end

    def row(label, amount)
      amount += " " unless amount.end_with?(")") # so the digits line up with bracketed figures
      "#{label[0, WIDTH - 18].ljust(WIDTH - 17)} #{amount.rjust(16)}"
    end

    def notes
      ["Notes\n#{"=" * WIDTH}", *@s.notes.map do |n|
        ["#{n.number}. #{n.title}: #{n.working}",
         *n.postings.map { |name, amount| "     #{amount.positive? ? "Dr" : "  Cr"} #{name} #{Money.format(amount.abs)}" }].join("\n")
      end].join("\n")
    end

    def ratios
      ["Ratios\n#{"=" * WIDTH}", *@s.ratios.map { |name, value| row("  #{name}", value || "n/a") }].join("\n")
    end
  end
end
