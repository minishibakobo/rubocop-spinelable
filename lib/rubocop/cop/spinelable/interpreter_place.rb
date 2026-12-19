# frozen_string_literal: true

module RuboCop
  module Cop
    module Spinelable
      class InterpreterPlace < Refusal
        private

        def interpreter?
          true
        end

        def settings
          config.for_cop("Spinelable/Refusal")
        end
      end
    end
  end
end
