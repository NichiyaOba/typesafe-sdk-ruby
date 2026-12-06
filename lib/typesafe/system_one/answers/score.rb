# frozen_string_literal: true

module TypeSafe
  module SystemOne
    module Answers
      Score = Data.define(:score, :legend, :probabilities, :confidence) do
        def self.from_h(hash, label)
          new(
            score: Answers.number(hash, 'score', label),
            legend: Answers.fetch(hash, 'legend', label, Hash),
            probabilities: Answers.fetch(hash, 'probabilities', label, Hash),
            confidence: Answers.number(hash, 'confidence', label)
          )
        end
      end
    end
  end
end
