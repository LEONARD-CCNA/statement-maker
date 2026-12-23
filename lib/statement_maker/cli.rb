# frozen_string_literal: true

require "optparse"

module StatementMaker
  class CLI
    FORMATS = { "text" => TextReport, "html" => HtmlReport, "csv" => CsvReport }.freeze

    def self.run(argv, out: $stdout, err: $stderr) = new(out, err).run(argv)

    def initialize(out, err)
      @out = out
      @err = err
      @format = nil
      @file = nil
    end

    # Returns the exit code: 0 for success, 1 for a problem, 2 for a trial balance that needs attention.
    def run(argv)
      args = options.parse(argv)
      case args.shift
      when "make" then make(*args)
      when "check" then check(*args)
      else
        @out.puts options
        0
      end
    rescue Error, OptionParser::ParseError, SystemCallError => e
      @err.puts e.message
      1
    end

    private

    def options
      @options ||= OptionParser.new do |o|
        o.banner = <<~TEXT
          Usage:
            statement-maker check <trial_balance.csv>
            statement-maker make <trial_balance.csv> <adjustments.yml> [options]
        TEXT
        o.on("-f", "--format FORMAT", FORMATS.keys, "text, html or csv (default: from the file name, or text)") { |v| @format = v }
        o.on("-o", "--output FILE", "write to a file instead of the screen") { |v| @file = v }
      end
    end

    def make(tb_path = nil, adjustments_path = nil, *)
      raise Error, "Give a trial balance and an adjustments file. See --help." unless adjustments_path

      data = Adjustments.read(adjustments_path)
      adjustments = Adjustments.new(TrialBalance.read(tb_path), data["adjustments"])
      statements = Statements.new(adjustments, business: data.fetch("business", "Business"), year_end: data.fetch("year_end", "year end"))
      report = FORMATS.fetch(@format || File.extname(@file.to_s).delete("."), TextReport).new(statements).to_s
      if @file
        File.write(@file, report)
        @out.puts "Saved #{@file}."
      else
        @out.puts report
      end
      0
    end

    def check(tb_path = nil, *)
      raise Error, "Give a trial balance to check. See --help." unless tb_path

      tb = TrialBalance.read(tb_path)
      doctor = Doctor.new(tb)
      @out.puts "Debits  #{Money.format(tb.debits).rjust(18)}", "Credits #{Money.format(tb.credits).rjust(18)}"
      @out.puts tb.balanced? ? "It balances." : "It is out by #{Money.format(doctor.difference.abs)}."
      doctor.findings.each { |f| @out.puts "- #{f}" }
      tb.balanced? && doctor.findings.empty? ? 0 : 2
    end
  end
end
