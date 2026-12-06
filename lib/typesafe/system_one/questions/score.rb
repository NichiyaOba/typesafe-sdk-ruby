# frozen_string_literal: true

module TypeSafe
  module SystemOne
    module Questions
      Score = Data.define(:instructions, :criteria) do
        def initialize(instructions:, criteria:)
          raise ArgumentError, 'instructions is required' if instructions.nil?
          unless criteria.is_a?(Array) && !criteria.empty?
            raise ArgumentError, 'criteria must be a non-empty Array'
          end

          super(instructions: instructions, criteria: criteria.dup.freeze)
        end

        def to_h
          { type: 'score', instructions: instructions, criteria: criteria }
        end
      end
    end
  end
end
