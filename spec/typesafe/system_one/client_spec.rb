# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TypeSafe::SystemOne::Client do
  subject(:client) { described_class.new(api_key: 'secret-key') }

  let(:url) { 'https://api.typesafe.ai/v1/systemone' }
  let(:q) { TypeSafe::SystemOne::Questions }
  let(:secret_state) { 'TOP-SECRET-STATE-TEXT' }
  let(:questions) do
    {
      tone: q::Choice.new(instructions: 'Tone?', criteria: { angry: 'upset', calm: nil }),
      urgency: q::Score.new(instructions: 'Urgent?', criteria: %w[low high]),
      spam: q::Noul.new(instructions: 'Spam?'),
      logo: q::Box.new(instructions: 'Logo')
    }
  end
  let(:ok_body) do
    {
      model: 'jev-20260915',
      answers: {
        tone: { type: 'choice', choice: 'angry', probabilities: { angry: 0.8, calm: 0.2 }, confidence: 0.9 },
        urgency: { type: 'score', score: 1.7, confidence: 0.8, legend: { '0' => 'low', '1' => 'high' },
                   probabilities: { '0' => 0.3, '1' => 0.7 } },
        spam: { type: 'noul', noul: 0.98 },
        logo: { type: 'box', box: { top: 0.2, bottom: 0.66, left: 0.19, right: 0.68 }, confidence: nil }
      },
      usage: { input_tokens: 120, output_tokens: 12 }
    }.to_json
  end
  let(:json_headers) { { 'Content-Type' => 'application/json' } }

  def ask
    client.ask(state: secret_state, questions: questions)
  end

  before { allow(client).to receive(:pause) }

  describe 'success' do
    it 'sends the expected headers and body and converts the four answer types' do
      stub = stub_request(:post, url).with do |req|
        body = JSON.parse(req.body)
        req.headers['Authorization'] == 'Bearer secret-key' &&
          req.headers['User-Agent'] == "typesafe-system-one/#{TypeSafe::SystemOne::VERSION} ruby/#{RUBY_VERSION}" &&
          req.headers['Content-Type'] == 'application/json' &&
          body['model'] == 'jev-latest' && body['state'] == secret_state &&
          body['questions']['tone'] == { 'type' => 'choice', 'instructions' => 'Tone?',
                                         'criteria' => { 'angry' => 'upset', 'calm' => nil } } &&
          body['questions']['spam'] == { 'type' => 'noul', 'instructions' => 'Spam?' } &&
          !body.key?('assets')
      end.to_return(status: 200, body: ok_body, headers: json_headers)

      response = ask

      expect(stub).to have_been_requested.once
      expect(response.model).to eq('jev-20260915')
      expect(response.usage).to eq(TypeSafe::SystemOne::Usage.new(input_tokens: 120, output_tokens: 12))
      expect(response.answers['tone']).to have_attributes(choice: 'angry', confidence: 0.9)
      expect(response.answers['urgency']).to have_attributes(score: 1.7, legend: { '0' => 'low', '1' => 'high' })
      expect(response.answers['spam'].noul).to eq(0.98)
      expect(response.answers['logo']).to have_attributes(top: 0.2, bottom: 0.66, left: 0.19, right: 0.68, confidence: nil)
    end

    it 'stringifies symbol question names and sends assets' do
      image = TypeSafe::SystemOne::Image.new(data: 'abc', format: :png)
      stub = stub_request(:post, url).with do |req|
        JSON.parse(req.body)['assets'] == { 'a1' => { 'type' => 'image', 'format' => 'png', 'data_base64' => 'YWJj' } }
      end.to_return(status: 200, body: ok_body, headers: json_headers)

      client.ask(state: 's', questions: questions, assets: { a1: image })

      expect(stub).to have_been_requested
    end

    it 'opts into images with the TypeSafe-Danger-Zone-Images header only when assets are sent' do
      image = TypeSafe::SystemOne::Image.new(data: 'abc', format: :png)
      stub_request(:post, url).to_return(status: 200, body: ok_body, headers: json_headers)

      client.ask(state: 's', questions: questions, assets: { a1: image })
      client.ask(state: 's', questions: questions)

      expect(a_request(:post, url).with(headers: { 'TypeSafe-Danger-Zone-Images' => 'true' })).to have_been_made.once
    end

    it 'uses the model passed to #ask' do
      stub = stub_request(:post, url).with { |req| JSON.parse(req.body)['model'] == 'other' }
                                     .to_return(status: 200, body: ok_body)
      client.ask(state: 's', questions: questions, model: 'other')
      expect(stub).to have_been_requested
    end
  end

  describe 'retries' do
    it 'honors retry-after on 429 then succeeds' do
      stub_request(:post, url)
        .to_return({ status: 429, body: '{"error":"slow down"}', headers: { 'retry-after' => '2' } },
                   { status: 200, body: ok_body })

      expect(ask.model).to eq('jev-20260915')
      expect(client).to have_received(:pause).with(2.0).once
    end

    it 'prefers retry-after-ms over retry-after' do
      stub_request(:post, url)
        .to_return({ status: 503, headers: { 'retry-after-ms' => '1500', 'retry-after' => '9' } },
                   { status: 200, body: ok_body })

      ask
      expect(client).to have_received(:pause).with(1.5)
    end

    it 'raises APIError after 3 attempts on persistent 500' do
      stub = stub_request(:post, url).to_return(status: 500, body: '{"message":"boom"}',
                                                headers: { 'x-typesafe-request-id' => 'req_1' })

      expect { ask }.to raise_error(TypeSafe::SystemOne::APIError) { |e|
        expect(e.status).to eq(500)
        expect(e.request_id).to eq('req_1')
        expect(e.message).to eq('500 boom (request_id=req_1)')
      }
      expect(stub).to have_been_requested.times(3)
      expect(client).to have_received(:pause).twice
    end

    it 'does not retry 422' do
      body = { detail: [{ loc: %w[body state], msg: 'Field required', type: 'missing' }] }.to_json
      stub = stub_request(:post, url).to_return(status: 422, body: body)

      expect { ask }.to raise_error(TypeSafe::SystemOne::APIError, '422 state: Field required')
      expect(stub).to have_been_requested.once
    end

    it 'retries timeouts and then succeeds' do
      stub_request(:post, url).to_timeout.then.to_return(status: 200, body: ok_body)

      expect(ask.model).to eq('jev-20260915')
      expect(client).to have_received(:pause).once
    end

    it 'raises TimeoutError when every attempt times out' do
      stub = stub_request(:post, url).to_timeout

      expect { ask }.to raise_error(TypeSafe::SystemOne::TimeoutError)
      expect(stub).to have_been_requested.times(3)
    end

    it 'retries connection failures' do
      stub_request(:post, url).to_raise(Faraday::ConnectionFailed.new('x')).then.to_return(status: 200, body: ok_body)

      expect(ask.model).to eq('jev-20260915')
    end

    it 'gives up without waiting when retry-after exceeds the 30 second budget' do
      stub = stub_request(:post, url).to_return(status: 429, headers: { 'retry-after' => '60' })

      expect { ask }.to raise_error(TypeSafe::SystemOne::APIError)
      expect(stub).to have_been_requested.once
      expect(client).not_to have_received(:pause)
    end
  end

  describe 'configuration' do
    it 'raises ConfigurationError for an empty key before sending' do
      stub = stub_request(:post, url)
      empty = described_class.new(api_key: '  ')

      expect { empty.ask(state: 's', questions: questions) }.to raise_error(TypeSafe::SystemOne::ConfigurationError)
      expect(stub).not_to have_been_requested
    end

    it 'reads key, base url and model from ENV' do
      stub_const('ENV', ENV.to_h.merge('TYPESAFE_API_KEY' => 'env-key', 'TYPESAFE_BASE_URL' => 'https://example.test/',
                                       'TYPESAFE_DEFAULT_MODEL' => 'env-model'))
      stub = stub_request(:post, 'https://example.test/v1/systemone').with do |req|
        req.headers['Authorization'] == 'Bearer env-key' && JSON.parse(req.body)['model'] == 'env-model'
      end.to_return(status: 200, body: ok_body)

      described_class.new.ask(state: 's', questions: questions)

      expect(stub).to have_been_requested
    end
  end

  describe 'bad responses' do
    it 'raises ResponseError for broken JSON' do
      stub_request(:post, url).to_return(status: 200, body: '{not json')
      expect { ask }.to raise_error(TypeSafe::SystemOne::ResponseError)
    end

    it 'raises ResponseError when the body is not an object' do
      stub_request(:post, url).to_return(status: 200, body: '[]')
      expect { ask }.to raise_error(TypeSafe::SystemOne::ResponseError)
    end

    it 'raises ResponseError when answers are missing' do
      stub_request(:post, url).to_return(status: 200, body: { model: 'm', usage: { input_tokens: 1, output_tokens: 1 } }.to_json)
      expect { ask }.to raise_error(TypeSafe::SystemOne::ResponseError, /answers/)
    end

    it 'raises ResponseError when an answer for a question is missing' do
      body = JSON.parse(ok_body)
      body['answers'].delete('logo')
      stub_request(:post, url).to_return(status: 200, body: body.to_json)
      expect { ask }.to raise_error(TypeSafe::SystemOne::ResponseError, /logo/)
    end

    it 'raises ResponseError for an unknown answer type' do
      body = JSON.parse(ok_body)
      body['answers']['spam'] = { 'type' => 'mystery' }
      stub_request(:post, url).to_return(status: 200, body: body.to_json)
      expect { ask }.to raise_error(TypeSafe::SystemOne::ResponseError, /mystery/)
    end
  end

  describe 'answer type checks' do
    it 'raises ResponseError when an answer type does not match its question' do
      body = JSON.parse(ok_body)
      body['answers']['tone'] = { 'type' => 'noul', 'noul' => 0.4 }
      stub_request(:post, url).to_return(status: 200, body: body.to_json)
      expect { ask }.to raise_error(TypeSafe::SystemOne::ResponseError, /does not match/)
    end

    it 'ignores answers for questions that were not sent' do
      body = JSON.parse(ok_body)
      body['answers']['extra'] = { 'type' => 'future_type' }
      stub_request(:post, url).to_return(status: 200, body: body.to_json)
      expect(ask.answers.keys).to eq(%w[tone urgency spam logo])
    end
  end

  describe 'request argument checks' do
    it 'rejects a nil state, colliding question names and bad assets' do
      choice = q::Choice.new(instructions: 'x', criteria: { a: nil })
      expect { client.ask(state: nil, questions: questions) }.to raise_error(ArgumentError)
      expect { client.ask(state: 's', questions: { tone: choice, 'tone' => choice }) }.to raise_error(ArgumentError)
      expect { client.ask(state: 's', questions: questions, assets: { 'a' => 'bytes' }) }.to raise_error(ArgumentError)
      expect { client.ask(state: 's', questions: questions, assets: 'x') }.to raise_error(ArgumentError)
      image = TypeSafe::SystemOne::Image.new(data: 'abc', format: 'png')
      expect { client.ask(state: 's', questions: questions, assets: { a: image, 'a' => image }) }
        .to raise_error(ArgumentError)
      expect { described_class.new(api_key: "key\nX").ask(state: 's', questions: questions) }
        .to raise_error(TypeSafe::SystemOne::ConfigurationError) { |e| expect(e.message).not_to include("key\nX") }
      expect(a_request(:post, url)).not_to have_been_made
    end
  end

  describe 'inspect' do
    it 'does not print the API key' do
      expect([client.inspect, client.to_s, client.pretty_inspect]).to all(satisfy { |text| !text.include?('secret-key') })
    end
  end

  describe 'state confidentiality' do
    it 'never puts the request state into error messages' do
      [{ status: 500, body: 'oops' }, { status: 422, body: '{"detail":[{"msg":"bad"}]}' }, { status: 200, body: 'junk' }].each do |reply|
        stub_request(:post, url).to_return(reply)
        expect { ask }.to raise_error(TypeSafe::SystemOne::Error) { |e| expect(e.message).not_to include(secret_state) }
      end
      stub_request(:post, url).to_timeout
      expect { ask }.to raise_error(TypeSafe::SystemOne::Error) { |e| expect(e.message).not_to include(secret_state) }
    end
  end

  describe 'question argument checks' do
    it 'rejects empty questions and non-question values' do
      expect { client.ask(state: 's', questions: {}) }.to raise_error(ArgumentError)
      expect { client.ask(state: 's', questions: { a: { type: 'noul' } }) }.to raise_error(ArgumentError)
    end
  end
end
