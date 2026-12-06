# frozen_string_literal: true

module TypeSafe
  module SystemOne
    IMAGE_FORMATS = %w[png jpg jpeg].freeze

    Image = Data.define(:data, :format) do
      def self.from_file(path)
        extension = File.extname(path).delete_prefix('.').downcase
        new(data: File.binread(path), format: extension)
      end

      def initialize(data:, format:)
        normalized = format.to_s.downcase
        unless IMAGE_FORMATS.include?(normalized)
          raise ArgumentError, "format must be one of #{IMAGE_FORMATS.join(', ')}"
        end
        raise ArgumentError, 'data must be a non-empty String' unless data.is_a?(String) && !data.empty?

        super(data: data, format: normalized)
      end

      def inspect
        "#<data #{self.class.name} format=#{format.inspect} bytes=#{data.bytesize}>"
      end
      alias_method :to_s, :inspect

      def pretty_print(printer)
        printer.text(inspect)
      end

      def to_h
        { type: 'image', format: format, data_base64: [data].pack('m0') }
      end
    end
  end
end
