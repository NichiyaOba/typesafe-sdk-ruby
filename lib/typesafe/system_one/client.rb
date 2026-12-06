# frozen_string_literal: true

require 'faraday'
require 'json'
require 'time'
require 'timeout'

module TypeSafe
  module SystemOne
    class Client
      DEFAULT_BASE_URL = 'https://api.typesafe.ai'
      DEFAULT_MODEL = 'jev-latest'
      DEFAULT_TIMEOUT = 10
      PATH = '/v1/systemone'
      MAX_RETRIES = 2
      RETRYABLE_STATUSES = [408, 429, *500..599].freeze
      BACKOFF_INITIAL = 0.5
      BACKOFF_MAX = 5.0
      BACKOFF_JITTER = 0.25
      TOTAL_RETRY_BUDGET = 30.0
      QUESTION_TYPES = [Questions::Choice, Questions::Score, Questions::Noul, Questions::Box].freeze
      IMAGES_OPT_IN_HEADER = 'TypeSafe-Danger-Zone-Images'
      USER_AGENT = "typesafe-system-one/#{VERSION} ruby/#{RUBY_VERSION}".freeze

      def initialize(api_key: ENV.fetch('TYPESAFE_API_KEY', nil), base_url: nil, model: nil, timeout: DEFAULT_TIMEOUT)
        @api_key = api_key.to_s.strip
        @base_url = (base_url || env_or('TYPESAFE_BASE_URL', DEFAULT_BASE_URL)).chomp('/')
        @model = model || env_or('TYPESAFE_DEFAULT_MODEL', DEFAULT_MODEL)
        @timeout = timeout
      end

      def ask(state:, questions:, model: nil, assets: nil)
        raise ConfigurationError, 'API key is empty; set TYPESAFE_API_KEY or pass api_key:' if @api_key.empty?
        # Net::HTTP rejects such a header with an ArgumentError that quotes the whole value, i.e. the key.
        raise ConfigurationError, 'API key contains control characters' if @api_key.match?(/[[:cntrl:]]/)

        raise ArgumentError, 'state is required' if state.nil?

        normalized = normalize_questions(questions)
        body = build_body(state, normalized, model || @model, normalize_assets(assets))
        headers = request_headers
        headers[IMAGES_OPT_IN_HEADER] = 'true' if body.key?(:assets)
        response = post_with_retries(JSON.generate(body), headers)
        expected_types = normalized.transform_values { |question| question.to_h[:type] }
        Response.from_h(parse_success(response), expected_types: expected_types)
      end

      def inspect
        "#<#{self.class.name} base_url=#{@base_url.inspect} model=#{@model.inspect} timeout=#{@timeout} api_key=[REDACTED]>"
      end
      alias_method :to_s, :inspect

      def pretty_print(printer)
        printer.text(inspect)
      end

      private

      def env_or(name, default)
        value = ENV.fetch(name, nil).to_s.strip
        value.empty? ? default : value
      end

      def normalize_questions(questions)
        raise ArgumentError, 'questions must be a non-empty Hash' unless questions.is_a?(Hash) && !questions.empty?

        names = questions.keys.map(&:to_s)
        raise ArgumentError, 'question names must be unique after conversion to String' if names.uniq.size != names.size

        questions.to_h do |name, question|
          unless QUESTION_TYPES.any? { |type| question.is_a?(type) }
            raise ArgumentError, "question #{name.to_s.inspect} must be a TypeSafe::SystemOne::Questions object"
          end

          [name.to_s, question]
        end
      end

      def normalize_assets(assets)
        return nil if assets.nil?
        raise ArgumentError, 'assets must be a Hash of TypeSafe::SystemOne::Image' unless assets.is_a?(Hash)
        return nil if assets.empty?
        unless assets.values.all?(Image)
          raise ArgumentError, 'assets must be a Hash of TypeSafe::SystemOne::Image'
        end

        normalized = assets.to_h { |key, image| [key.to_s, image] }
        raise ArgumentError, 'asset names must be unique after conversion to String' if normalized.size != assets.size

        normalized
      end

      def build_body(state, questions, model, assets)
        body = {
          model: model,
          state: state,
          questions: questions.transform_values(&:to_h)
        }
        body[:assets] = assets.transform_values(&:to_h) if assets
        body
      end

      def connection
        @connection ||= Faraday.new do |f|
          f.options.timeout = @timeout
          f.options.open_timeout = @timeout
          f.adapter Faraday.default_adapter
        end
      end

      def request_headers
        {
          'Authorization' => "Bearer #{@api_key}",
          'Content-Type' => 'application/json',
          'Accept' => 'application/json',
          'User-Agent' => USER_AGENT
        }
      end

      def post_with_retries(payload, headers)
        started = monotonic_now
        attempt = 0
        begin
          attempt += 1
          perform(payload, headers)
        rescue APIError, ConnectionError => e
          delay = next_delay(e, attempt, started)
          raise unless delay

          pause(delay)
          retry
        end
      end

      # nil means give up: not retryable, out of attempts, or the wait would exceed the total budget.
      def next_delay(error, attempt, started)
        return nil unless attempt <= MAX_RETRIES && retryable?(error)

        delay = retry_delay(error, attempt)
        monotonic_now - started + delay < TOTAL_RETRY_BUDGET ? delay : nil
      end

      def retryable?(error)
        return true if error.is_a?(ConnectionError)

        RETRYABLE_STATUSES.include?(error.status)
      end

      def perform(payload, headers)
        response = connection.post("#{@base_url}#{PATH}", payload, headers)
        return response if response.status.between?(200, 299)

        raise APIError.new(status: response.status, body: parse_error_body(response.body), headers: response.headers)
      rescue Faraday::TimeoutError => e
        raise TimeoutError, "Request timed out (timeout=#{@timeout}): #{e.class}"
      rescue Faraday::ConnectionFailed, Faraday::SSLError => e
        raise open_timeout_error if e.wrapped_exception.is_a?(::Timeout::Error)

        raise ConnectionError, "Connection failed: #{e.class}"
      rescue Faraday::Error => e
        raise ConnectionError, "Request failed: #{e.class}"
      end

      # Faraday reports connect timeouts as ConnectionFailed wrapping Timeout::Error.
      def open_timeout_error
        TimeoutError.new("Request timed out (timeout=#{@timeout})")
      end

      def parse_error_body(raw)
        return nil if raw.nil? || raw.empty?

        JSON.parse(raw)
      rescue JSON::ParserError
        raw
      end

      def parse_success(response)
        JSON.parse(response.body.to_s)
      rescue JSON::ParserError
        raise ResponseError, 'Response body is not valid JSON'
      end

      def retry_delay(error, attempt)
        from_header = error.is_a?(APIError) ? retry_after_seconds(error.headers) : nil
        from_header || backoff(attempt)
      end

      def backoff(attempt)
        base = [BACKOFF_INITIAL * (2**(attempt - 1)), BACKOFF_MAX].min
        (base * (1 - (rand * BACKOFF_JITTER))).round(3)
      end

      def retry_after_seconds(headers)
        millis = Float(headers['retry-after-ms'].to_s.strip, exception: false)
        return millis / 1000.0 if millis && millis >= 0 && millis.finite?

        parse_retry_after(headers['retry-after'].to_s.strip)
      end

      def parse_retry_after(raw)
        return nil if raw.empty?

        seconds = Float(raw, exception: false)
        return (seconds >= 0 && seconds.finite? ? seconds : nil) if seconds

        [(Time.httpdate(raw) - Time.now), 0.0].max
      rescue ArgumentError
        nil
      end

      def monotonic_now
        Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end

      def pause(seconds)
        sleep(seconds)
      end
    end
  end
end
