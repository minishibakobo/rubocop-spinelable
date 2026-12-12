# frozen_string_literal: true

require_relative "lib/rubocop/spinelable/version"

Gem::Specification.new do |spec|
  spec.name = "rubocop-spinelable"
  spec.version = RuboCop::Spinelable::VERSION
  spec.authors = ["bash0C7"]
  spec.summary = "An experimental RuboCop plugin that reports the Ruby code the Spinel compiler refuses."
  spec.homepage = "https://github.com/minishibakobo/rubocop-spinelable"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2"
  spec.files = Dir["lib/**/*.rb", "config/*.yml", "LICENSE", "README.md"]
  spec.metadata["default_lint_roller_plugin"] = "RuboCop::Spinelable::Plugin"
  spec.add_dependency "lint_roller", "~> 1.1"
  spec.add_dependency "rubocop", ">= 1.72"
end
