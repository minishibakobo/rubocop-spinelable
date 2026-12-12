# frozen_string_literal: true

require "lint_roller"

module RuboCop
  module Spinelable
    class Plugin < LintRoller::Plugin
      def about
        LintRoller::About.new(
          name: "rubocop-spinelable",
          version: VERSION,
          homepage: "https://github.com/minishibakobo/rubocop-spinelable",
          description: "Reports the Ruby code the Spinel compiler refuses to compile."
        )
      end

      def supported?(context)
        context.engine == :rubocop
      end

      def rules(_context)
        LintRoller::Rules.new(
          type: :path,
          config_format: :rubocop,
          value: Pathname.new(__dir__).join("../../../config/default.yml")
        )
      end
    end
  end
end
