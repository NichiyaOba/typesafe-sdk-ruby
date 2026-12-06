# frozen_string_literal: true

require 'webmock/rspec'
require 'typesafe/system_one'

WebMock.disable_net_connect!

RSpec.configure do |config|
  config.expect_with(:rspec) { |c| c.syntax = :expect }
  config.disable_monkey_patching!
  config.around do |example|
    saved = ENV.to_h.slice('TYPESAFE_API_KEY', 'TYPESAFE_BASE_URL', 'TYPESAFE_DEFAULT_MODEL')
    saved.each_key { |name| ENV.delete(name) }
    example.run
  ensure
    ENV.update(saved)
  end
end
