# frozen_string_literal: true

module TypeSafe
  module SystemOne
    Usage = Data.define(:input_tokens, :output_tokens) do
      def self.from_h(hash)
        unless hash.is_a?(Hash) && hash['input_tokens'].is_a?(Integer) && hash['output_tokens'].is_a?(Integer)
          raise ResponseError, 'Invalid response data at "usage"'
        end

        new(input_tokens: hash['input_tokens'], output_tokens: hash['output_tokens'])
      end
    end
  end
end
