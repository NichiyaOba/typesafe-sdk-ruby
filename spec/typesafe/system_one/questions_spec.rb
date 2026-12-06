# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TypeSafe::SystemOne::Questions do
  describe described_class::Choice do
    it 'builds the request shape with string keys in criteria' do
      question = described_class.new(instructions: 'x', criteria: { a: 'A', b: nil })
      expect(question.to_h).to eq(type: 'choice', instructions: 'x', criteria: { 'a' => 'A', 'b' => nil })
    end

    it 'rejects missing instructions, empty criteria, non-hash criteria and over 255 entries' do
      expect { described_class.new(instructions: nil, criteria: { a: 1 }) }.to raise_error(ArgumentError)
      expect { described_class.new(instructions: 'x', criteria: {}) }.to raise_error(ArgumentError)
      expect { described_class.new(instructions: 'x', criteria: %w[a]) }.to raise_error(ArgumentError)
      too_many = (1..256).to_h { |i| ["c#{i}", nil] }
      expect { described_class.new(instructions: 'x', criteria: too_many) }.to raise_error(ArgumentError)
      ok = (1..255).to_h { |i| ["c#{i}", nil] }
      expect { described_class.new(instructions: 'x', criteria: ok) }.not_to raise_error
      expect { described_class.new(instructions: 'x', criteria: { a: 1, 'a' => 2 }) }.to raise_error(ArgumentError)
    end
  end

  describe described_class::Score do
    it 'builds the request shape' do
      expect(described_class.new(instructions: 'x', criteria: %w[a b]).to_h)
        .to eq(type: 'score', instructions: 'x', criteria: %w[a b])
    end

    it 'rejects empty or non-array criteria and missing instructions' do
      expect { described_class.new(instructions: 'x', criteria: []) }.to raise_error(ArgumentError)
      expect { described_class.new(instructions: 'x', criteria: { a: 1 }) }.to raise_error(ArgumentError)
      expect { described_class.new(instructions: nil, criteria: %w[a]) }.to raise_error(ArgumentError)
    end
  end

  describe described_class::Noul do
    it 'omits criteria when not given and stringifies true/false keys' do
      expect(described_class.new(instructions: 'x').to_h).to eq(type: 'noul', instructions: 'x')
      expect(described_class.new(instructions: 'x', criteria: { true: 'y', false: 'n' }).to_h)
        .to eq(type: 'noul', instructions: 'x', criteria: { 'true' => 'y', 'false' => 'n' })
    end

    it 'rejects unknown criteria keys and missing instructions' do
      expect { described_class.new(instructions: 'x', criteria: { maybe: 'z' }) }.to raise_error(ArgumentError)
      expect { described_class.new(instructions: nil) }.to raise_error(ArgumentError)
    end
  end

  describe described_class::Box do
    it 'builds the request shape and requires instructions' do
      expect(described_class.new(instructions: 'x').to_h).to eq(type: 'box', instructions: 'x')
      expect { described_class.new(instructions: nil) }.to raise_error(ArgumentError)
    end
  end
end
