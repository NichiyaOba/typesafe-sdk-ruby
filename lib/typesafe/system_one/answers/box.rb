# frozen_string_literal: true

module TypeSafe
  module SystemOne
    module Answers
      Box = Data.define(:top, :bottom, :left, :right, :confidence) do
        def self.from_h(hash, label)
          edges = Answers.fetch(hash, 'box', label, Hash)
          new(
            top: Answers.number(edges, 'top', label),
            bottom: Answers.number(edges, 'bottom', label),
            left: Answers.number(edges, 'left', label),
            right: Answers.number(edges, 'right', label),
            confidence: Answers.fetch(hash, 'confidence', label, Numeric, NilClass)
          )
        end
      end
    end
  end
end
