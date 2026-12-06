# frozen_string_literal: true

module TypeSafe
  module SystemOne
    module Answers
      Noul = Data.define(:noul) do
        def self.from_h(hash, label)
          new(noul: Answers.number(hash, 'noul', label))
        end
      end
    end
  end
end
