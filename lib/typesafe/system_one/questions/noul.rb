# frozen_string_literal: true

module TypeSafe
  module SystemOne
    module Questions
      Noul = Data.define(:instructions, :criteria) do
        def initialize(instructions:, criteria: nil)
          raise ArgumentError, 'instructions is required' if instructions.nil?
          raise ArgumentError, 'criteria must be a Hash or nil' unless criteria.nil? || criteria.is_a?(Hash)

          normalized = criteria&.transform_keys(&:to_s)
          unknown = normalized ? normalized.keys - %w[true false] : []
          raise ArgumentError, 'criteria keys must be true and/or false' unless unknown.empty?
          raise ArgumentError, 'criteria keys must be unique' if normalized && normalized.size != criteria.size

          super(instructions: instructions, criteria: normalized&.freeze)
        end

        def to_h
          base = { type: 'noul', instructions: instructions }
          criteria ? base.merge(criteria: criteria) : base
        end
      end
    end
  end
end
