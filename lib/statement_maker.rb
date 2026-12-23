# frozen_string_literal: true

require_relative "statement_maker/money"
require_relative "statement_maker/trial_balance"
require_relative "statement_maker/doctor"
require_relative "statement_maker/adjustments"
require_relative "statement_maker/statements"
require_relative "statement_maker/text_report"
require_relative "statement_maker/html_report"
require_relative "statement_maker/csv_report"
require_relative "statement_maker/cli"

module StatementMaker
  # A problem with what the user gave us, worded for them.
  class Error < StandardError; end
end
