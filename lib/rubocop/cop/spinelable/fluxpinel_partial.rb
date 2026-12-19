# frozen_string_literal: true

module RuboCop
  module Cop
    module Spinelable
      class FluxpinelPartial < Refusal
        private

        def level
          "partial"
        end

        def settings
          config.for_cop("Spinelable/Refusal")
        end
      end
    end
  end
end
