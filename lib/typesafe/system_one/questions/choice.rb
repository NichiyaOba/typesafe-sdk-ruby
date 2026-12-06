# frozen_string_literal: true

module TypeSafe
  module SystemOne
    MAX_CHOICE_CRITERIA = 255

    module Questions
      Choice = Data.define(:instructions, :criteria) do
        def initialize(instructions:, criteria:)
          raise ArgumentError, 'instructions is required' if instructions.nil?
          unless criteria.is_a?(Hash) && (1..MAX_CHOICE_CRITERIA).cover?(criteria.size)
            raise ArgumentError, "criteria must be a Hash with 1 to #{MAX_CHOICE_CRITERIA} entries"
          end

          normalized = criteria.transform_keys(&:to_s)
          raise ArgumentError, 'criteria keys must be unique after conversion to String' if normalized.size != criteria.size

          super(instructions: instructions, criteria: normalized.freeze)
        end

        def to_h
          { type: 'choice', instructions: instructions, criteria: criteria }
        end
      end
    end
  end
end
