# frozen_string_literal: true

module TypeSafe
  module SystemOne
    Response = Data.define(:model, :answers, :usage) do
      def self.from_h(hash, expected_types:)
        raise ResponseError, 'Response body is not a JSON object' unless hash.is_a?(Hash)
        raise ResponseError, 'Invalid response data at "model"' unless hash['model'].is_a?(String)

        answers = hash['answers']
        raise ResponseError, 'Invalid response data at "answers"' unless answers.is_a?(Hash)

        built = expected_types.to_h do |name, type|
          raise ResponseError, "Missing answer for question #{name.inspect}" unless answers.key?(name)

          [name, Answers.build(answers[name], name: name, expected_type: type)]
        end
        new(model: hash['model'], answers: built.freeze, usage: Usage.from_h(hash['usage']))
      end
    end
  end
end
