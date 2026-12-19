# frozen_string_literal: true

module RuboCop
  module Cop
    module Spinelable
      class FluxpinelWhole < FluxpinelPartial
        private

        def level
          "whole"
        end
      end
    end
  end
end
