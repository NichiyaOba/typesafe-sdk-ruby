# frozen_string_literal: true

module TypeSafe
  module SystemOne
    module Questions
      Box = Data.define(:instructions) do
        def initialize(instructions:)
          raise ArgumentError, 'instructions is required' if instructions.nil?

          super
        end

        def to_h
          { type: 'box', instructions: instructions }
        end
      end
    end
  end
end
