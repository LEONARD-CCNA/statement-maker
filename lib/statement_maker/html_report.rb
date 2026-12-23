# frozen_string_literal: true

require "erb"

module StatementMaker
  # One self-contained page that prints cleanly on A4.
  class HtmlReport
    TEMPLATE = ERB.new(<<~HTML, trim_mode: "-")
      <!doctype html>
      <html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
      <title><%= h @s.business %>, year ended <%= h @s.year_end %></title>
      <style>
        body { font: 15px/1.45 Georgia, serif; color: #1d1d1b; max-width: 720px; margin: 2rem auto; padding: 0 1rem; }
        section { margin-bottom: 3rem; } h1 { font-size: 1.35rem; margin: 0; } h2 { font-size: 1.05rem; font-weight: normal; margin: .2rem 0 1rem; }
        table { width: 100%; border-collapse: collapse; } td, th { padding: .22rem 0; text-align: left; }
        td + td { text-align: right; font-variant-numeric: tabular-nums; white-space: nowrap; }
        .heading th { padding-top: 1rem; } .item td:first-child { padding-left: 1.2rem; }
        .subtotal td + td { border-top: 1px solid; } .total { font-weight: bold; } .total td { padding-top: .7rem; }
        .total td + td { border-bottom: 3px double; } .cr { padding-left: 2rem; } li { margin-bottom: .7rem; }
        @media print { body { margin: 0; max-width: none; } section { break-after: page; } section:last-child { break-after: auto; } }
      </style></head><body>
      <%- tables.each do |title, lines| -%>
      <section><h1><%= h @s.business %></h1><h2><%= h title %></h2><table>
      <%- lines.each do |l| -%>
      <%- if l.style == :heading -%><tr class="heading"><th colspan="2"><%= h l.label %></th></tr>
      <%- else -%><tr class="<%= l.style %>"><td><%= h l.label %></td><td><%= Money.format(l.amount) %></td></tr>
      <%- end -%>
      <%- end -%>
      </table></section>
      <%- end -%>
      <section><h1>Notes</h1><ol>
      <%- @s.notes.each do |n| -%>
      <li><strong><%= h n.title %></strong>: <%= h n.working %>
      <%- n.postings.each do |name, amount| -%><div class="<%= amount.positive? ? "dr" : "cr" %>"><%= amount.positive? ? "Dr" : "Cr" %> <%= h name %> <%= Money.format(amount.abs) %></div><%- end -%></li>
      <%- end -%>
      </ol><h1>Ratios</h1><table>
      <%- @s.ratios.each do |name, value| -%><tr><td><%= name %></td><td><%= value || "n/a" %></td></tr>
      <%- end -%>
      </table></section></body></html>
    HTML

    def initialize(statements) = @s = statements

    def to_s = TEMPLATE.result(binding)

    private

    def h(text) = ERB::Util.html_escape(text)

    def tables
      { "Income statement for the year ended #{@s.year_end}" => @s.income_statement,
        "Statement of financial position at #{@s.year_end}" => @s.financial_position }
    end
  end
end
