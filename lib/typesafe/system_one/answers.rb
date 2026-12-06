# frozen_string_literal: true

module TypeSafe
  module SystemOne
    module Answers
      BUILDERS = {
        'choice' => Choice,
        'score' => Score,
        'noul' => Noul,
        'box' => Box
      }.freeze

      def self.build(hash, name:, expected_type:)
        raise ResponseError, "Invalid answer for #{name.inspect}" unless hash.is_a?(Hash)

        builder = BUILDERS[hash['type']]
        raise ResponseError, "Unknown answer type #{hash['type'].inspect} for #{name.inspect}" unless builder
        if hash['type'] != expected_type
          raise ResponseError, "Answer type #{hash['type'].inspect} does not match question type #{expected_type.inspect} for #{name.inspect}"
        end

        builder.from_h(hash, name.to_s)
      end

      def self.fetch(hash, key, label, *classes)
        value = hash[key]
        return value if classes.any? { |klass| value.is_a?(klass) }

        raise ResponseError, "Invalid response data at answers.#{label}.#{key}"
      end

      def self.number(hash, key, label)
        fetch(hash, key, label, Numeric)
      end
    end
  end
end
