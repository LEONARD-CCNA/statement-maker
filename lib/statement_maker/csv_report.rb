# frozen_string_literal: true

require "csv"

module StatementMaker
  class CsvReport
    def initialize(statements) = @s = statements

    def to_s
      CSV.generate do |csv|
        csv << %w[statement line amount kind]
        { "income statement" => @s.income_statement, "financial position" => @s.financial_position }.each do |name, lines|
          lines.each { |l| csv << [name, l.label, l.amount && Kernel.format("%.2f", l.amount/100r), l.style] }
        end
      end
    end
  end
end
