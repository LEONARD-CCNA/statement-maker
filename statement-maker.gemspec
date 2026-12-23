# frozen_string_literal: true

Gem::Specification.new do |s|
  s.name = "statement-maker"
  s.version = "1.0.0"
  s.summary = "Turns a trial balance and year-end adjustments into financial statements"
  s.authors = ["Leonard Kiprotich"]
  s.license = "MIT"
  s.homepage = "https://github.com/LEONARD-CCNA/statement-maker"
  s.required_ruby_version = ">= 3.3"
  s.files = Dir["lib/**/*", "exe/*", "README.md", "LICENSE"]
  s.bindir = "exe"
  s.executables = ["statement-maker"]
  s.add_dependency "csv", "~> 3.2"
  s.metadata["rubygems_mfa_required"] = "true"
end
