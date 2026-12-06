# frozen_string_literal: true

module TypeSafe
  module SystemOne
    module Answers
      Choice = Data.define(:choice, :probabilities, :confidence) do
        def self.from_h(hash, label)
          new(
            choice: Answers.fetch(hash, 'choice', label, String),
            probabilities: Answers.fetch(hash, 'probabilities', label, Hash),
            confidence: Answers.number(hash, 'confidence', label)
          )
        end
      end
    end
  end
end
