# frozen_string_literal: true

module TypeSafe
  module SystemOne
    MAX_ERROR_BODY_LENGTH = 200

    class Error < StandardError; end

    class ConfigurationError < Error; end

    class ConnectionError < Error; end

    class TimeoutError < ConnectionError; end

    class ResponseError < Error; end

    # The server may echo the request (state) back in fields we do not know, so only known message fields reach #message.
    class APIError < Error
      REQUEST_ID_HEADER = 'x-typesafe-request-id'

      attr_reader :status, :body, :headers

      def initialize(status:, body: nil, headers: {})
        @status = status
        @body = body
        @headers = headers
        super(build_message)
      end

      def request_id
        headers[REQUEST_ID_HEADER]
      end

      def self.extract_message(body)
        return nil unless body.is_a?(Hash)

        from_error(body['error']) || from_text(body['message']) ||
          from_text(body['detail']) || from_detail(body['detail'])
      end

      def self.from_text(value)
        value.is_a?(String) ? value : nil
      end

      def self.from_error(error)
        return error if error.is_a?(String)

        error.is_a?(Hash) ? from_text(error['message']) : nil
      end

      def self.from_detail(detail)
        return from_text(detail['message']) if detail.is_a?(Hash)
        return nil unless detail.is_a?(Array)

        parts = detail.filter_map { |entry| detail_part(entry) }
        parts.empty? ? nil : parts.join('; ')
      end

      def self.detail_part(entry)
        return nil unless entry.is_a?(Hash) && entry['msg'].is_a?(String)

        loc = entry['loc']
        path = loc.is_a?(Array) ? loc.reject { |item| item == 'body' }.join('.') : ''
        path.empty? ? entry['msg'] : "#{path}: #{entry['msg']}"
      end

      private

      def build_message
        text = "#{status} #{detail_text}"
        id = request_id
        id ? "#{text} (request_id=#{id})" : text
      end

      def detail_text
        extracted = self.class.extract_message(body)
        return truncate(extracted) if extracted
        return 'status code (no body)' if body.nil?

        'status code (unrecognized body)'
      end

      def truncate(text)
        text.length > MAX_ERROR_BODY_LENGTH ? "#{text[0, MAX_ERROR_BODY_LENGTH]}…" : text
      end
    end
  end
end
