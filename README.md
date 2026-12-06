# typesafe-system-one

**Unofficial, experimental Ruby client for the [TypeSafe AI](https://typesafe.ai) System One API.**
This is a community prototype. It is not affiliated with, endorsed by, or supported by TypeSafe.
The API surface may change without notice before 1.0.

The client design follows the official Python SDK.

## Installation

```ruby
gem 'typesafe-system-one'
```

Requires Ruby 3.3 or later. The only runtime dependency is Faraday 2.

## Configuration

```ruby
require 'typesafe/system_one'

client = TypeSafe::SystemOne::Client.new(
  api_key: ENV['TYPESAFE_API_KEY'], # default
  base_url: 'https://api.typesafe.ai', # default; or TYPESAFE_BASE_URL
  model: 'jev-latest',                 # default; or TYPESAFE_DEFAULT_MODEL
  timeout: 10                          # seconds, default 10
)
```

An empty API key raises `TypeSafe::SystemOne::ConfigurationError` before anything is sent.

## Usage

All questions about one piece of content go in a single call. Question names are yours;
the response uses the same names.

```ruby
Q = TypeSafe::SystemOne::Questions

response = client.ask(
  state: { subject: 'Duplicate charge', message: 'I was charged twice. Please fix this ASAP.' },
  questions: {
    category: Q::Choice.new(
      instructions: 'What is this ticket about?',
      criteria: { billing: 'Payments and invoices', technical: 'Bugs and outages', other: nil }
    ),
    urgency: Q::Score.new(
      instructions: 'How urgent is this message?',
      criteria: ['Can wait', 'Needs attention this week', 'Needs attention today']
    ),
    is_billing: Q::Noul.new(
      instructions: 'Is this message about billing?',
      criteria: { true: 'Mentions a charge or invoice', false: 'Unrelated to payments' }
    )
  }
)

response.answers['category'].choice         # => "billing"
response.answers['category'].probabilities  # => { "billing" => 0.97, ... }
response.answers['urgency'].score           # => 1.8
response.answers['is_billing'].noul         # => 0.98
response.usage.input_tokens
```

`state` can be a String, Hash, or Array. Pass `model:` to `ask` to override the client's model.

### Box questions and images

```ruby
image = TypeSafe::SystemOne::Image.from_file('photo.png') # png, jpg, jpeg

response = client.ask(
  state: 'Photo: asset-1',
  assets: { 'asset-1' => image },
  questions: { logo: TypeSafe::SystemOne::Questions::Box.new(instructions: 'Locate the logo') }
)

box = response.answers['logo']
box.top; box.bottom; box.left; box.right # fractions (0-1) of image height / width
box.confidence                           # Float, or nil
```

The placeholder key (`asset-1`) is replaced by the image wherever it appears inside a string in
`state`, instructions, or criteria. Image assets need a vision-language model.

## Errors and retries

| Class | Raised when |
| --- | --- |
| `ConfigurationError` | the API key is empty |
| `APIError` | the server answered with a non-2xx status (`status`, `request_id`, `body`) |
| `ConnectionError` / `TimeoutError` | no response could be obtained |
| `ResponseError` | the response is not the expected JSON shape |

All inherit from `TypeSafe::SystemOne::Error`. Invalid questions or images raise `ArgumentError`.
Requests that carry `assets` are sent with `TypeSafe-Danger-Zone-Images: true`, the opt-in the API
requires for its experimental image support.

Error messages never include the request body (`state`). `APIError#body` and `#headers` are the
server's raw reply and may echo what you sent, so do not log them as-is.

Requests are retried up to 2 times on 408, 429, 5xx, connection failures, and timeouts.
`retry-after-ms` / `retry-after` are honored; otherwise the wait starts at 0.5 s and doubles
(max 5 s, 25% jitter). As in the official Python SDK, a retry is skipped when the time already
spent plus the next wait would reach 30 s. The last attempt can still run up to `timeout`, so one
call can take longer than 30 s in total. Like the official SDK, POST requests are retried, so a
request the server already processed may be sent (and billed) again.

## Development

```sh
bundle install
bundle exec rspec
```

## License

MIT
