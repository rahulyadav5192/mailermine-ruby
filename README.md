# MailerMine Ruby SDK

Official Ruby SDK for [MailerMine](https://mailermine.com): send transactional email, run
campaigns, manage contacts and domains, read analytics, and verify webhooks. Ships with an
ActionMailer delivery method.

[![Gem](https://img.shields.io/gem/v/mailermine.svg)](https://rubygems.org/gems/mailermine)
[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Same 18 resources and 174 methods as the Node, Python, PHP and Go SDKs. No runtime
dependencies.

## Installation

```ruby
# Gemfile
gem "mailermine"
```

Requires Ruby 2.6+.

## Quick start

```ruby
require "mailermine"

client = MailerMine::Client.new(api_key: ENV.fetch("MAILERMINE_API_KEY"))

response = client.emails.send(
  from: "Acme <hello@acme.com>",
  to: "user@example.com",
  subject: "Welcome to Acme",
  html: "<p>Thanks for signing up.</p>",
  text: "Thanks for signing up."
)

response.data[:uuid]   # => "9b1c…"
response[:status]      # shorthand for response.data[:status]
```

Or configure once and use the shared client:

```ruby
MailerMine.configure do |config|
  config.api_key = ENV.fetch("MAILERMINE_API_KEY")
  config.client_options = { max_retries: 3 }
end

MailerMine.client.emails.send(...)
```

## Rails (ActionMailer)

```ruby
# config/initializers/mailermine.rb
MailerMine.api_key = ENV.fetch("MAILERMINE_API_KEY")

# config/environments/production.rb
config.action_mailer.delivery_method = :mailermine
# or, instead of the initializer:
# config.action_mailer.mailermine_settings = { api_key: ENV["MAILERMINE_API_KEY"] }
```

Your mailers stay unchanged. HTML and text parts, cc/bcc, reply-to and attachments are
mapped automatically. MailerMine options travel as headers:

```ruby
mail(
  to: user.email,
  subject: "Your receipt",
  "X-MailerMine-Tags" => "billing,receipt",
  "X-MailerMine-Metadata" => { order_id: order.id }.to_json,
  "X-MailerMine-Idempotency-Key" => "receipt-#{order.id}",
  "X-MailerMine-Track-Opens" => "false"
)
```

Also supported: `X-MailerMine-Template-Id`, `X-MailerMine-Variables` (JSON) and
`X-MailerMine-Track-Clicks`. Other `X-*` headers are forwarded as custom headers (needs the
`allow_custom_headers` plan capability). After delivery the queued message's UUID is on
`message["X-MailerMine-Message-Id"]`.

Without Rails, use it with the `mail` gem:

```ruby
Mail.defaults { delivery_method MailerMine::Mailer, api_key: ENV["MAILERMINE_API_KEY"] }
```

## Configuration

```ruby
MailerMine::Client.new(
  api_key: "...",
  timeout: 10,            # seconds per attempt, default 30
  max_retries: 3,         # default 2; 0 disables
  max_retry_delay: 10,    # seconds, default 30
  base_url: "https://mailermine.com/api/v1",
  user_agent: "my-app/1.0"
)
```

Invalid options raise `ArgumentError`. The client is thread-safe.

## Calling conventions

Parameters use the API's snake_case names. Pass them as keywords or as a Hash (symbol or
string keys):

```ruby
client.contacts.create(email: "ada@example.com", first_name: "Ada", tag_names: ["vip"])
client.contacts.create({ "email" => "ada@example.com" })
client.contacts.list(status: "active", per_page: 50, page: 2)
```

Responses are `MailerMine::Response` objects: `data` (Hashes with symbol keys),
`message`, `success?`, `rate_limit` and `raw` (the undecoded body). List methods return a
`MailerMine::Collection`, which is `Enumerable` and has `pagination`:

```ruby
contacts = client.contacts.list(per_page: 100)
contacts.each { |contact| puts contact[:email] }
contacts.pagination.next_page? # => true
```

### Idempotent sends

Every send carries an `Idempotency-Key`. Without one the SDK generates a UUID and reuses it
across its own retries, so a retry never delivers twice. Pass your own to make retries
from your code safe too:

```ruby
client.emails.send({ from: "...", to: "...", template_id: "...", variables: { order_id: 42 } },
                   idempotency_key: "order-42-receipt")
```

## Resources

`emails`, `domains`, `templates`, `contacts`, `lists`, `segments`, `tags`, `audiences`,
`campaigns`, `analytics`, `events`, `messages`, `webhooks`, `suppressions`, `imports`,
`exports`, `projects`, `api_keys`.

```ruby
client.domains.create(domain: "mail.acme.com")
client.domains.dns_records(domain_id)
client.contacts.upsert(email: "ada@example.com", first_name: "Ada")
client.campaigns.create(name: "December news", subject: "What's new", template_uuid: tpl, segment_uuid: seg)
client.campaigns.schedule(campaign_id, scheduled_at: Time.now + 3600, timezone: "Europe/Paris")
client.analytics.opens(from: "2026-12-01", to: "2026-12-24")
client.suppressions.check("bounced@example.com").data[:suppressed]
client.imports.create(file: File.open("contacts.csv"))
```

## Errors

| Status | Exception |
|---|---|
| 401 | `MailerMine::AuthenticationError` |
| 403 with `errors.scope` | `MailerMine::MissingScopeError` (a `PlanError`; `#missing_scopes`) |
| 403 | `MailerMine::PlanError` |
| 404 | `MailerMine::NotFoundError` |
| 422 | `MailerMine::ValidationError` (`#errors`) |
| 429 | `MailerMine::RateLimitError` (`#retry_after`) |
| other / network | `MailerMine::ApiError` (`#status`, `0` for network errors) |

All inherit from `MailerMine::ApiError < MailerMine::Error`, and expose `#status`, `#body`,
`#rate_limit` and `#retryable?`.

```ruby
begin
  client.emails.send(params)
rescue MailerMine::ValidationError => e
  e.errors # => { "to" => ["The to field is required."] }
rescue MailerMine::ApiError => e
  retry_later if e.retryable?
end
```

## Retries and rate limits

429 responses are retried (honouring `Retry-After`, unless it exceeds `max_retry_delay`).
502/503/504 and network errors are retried for requests that are safe to repeat (GET, PUT,
DELETE, or any request with an `Idempotency-Key`). Backoff is exponential with jitter.

```ruby
client.rate_limit&.remaining          # latest X-RateLimit-* state
client.rate_limit&.seconds_until_reset
```

## Webhooks

Verify against the **raw** request body:

```ruby
class MailerMineWebhooksController < ActionController::API
  def create
    unless MailerMine::Webhooks.verify_headers(request.raw_post, request.headers, ENV["MAILERMINE_WEBHOOK_SECRET"])
      return head :unauthorized
    end

    event = JSON.parse(request.raw_post)
    case event["type"]
    when MailerMine::WebhookEvents::EMAIL_BOUNCED, MailerMine::WebhookEvents::EMAIL_COMPLAINED
      # suppress the address in your app
    end
    head :no_content
  end
end
```

Signatures older than five minutes are rejected; pass a tolerance in seconds as the last
argument (`0` disables the age check). `verify_headers` accepts Rails `request.headers`, a
Rack env, or a plain Hash.

## API key scopes

```ruby
client.api_keys.create(project_id, name: "Mailer", scopes: MailerMine::ScopePresets::SENDING_ONLY)
```

`MailerMine::Scopes::EMAILS_SEND`, `DOMAINS_READ`, … `ADMIN`; presets `SENDING_ONLY`,
`SENDING_AND_LOGS`, `MARKETING`.

## Development

```bash
ruby scripts/generate.rb   # regenerate lib/mailermine/generated from openapi.json
rake test
```

`lib/mailermine/generated/` is generated from `openapi.json`; never edit it by hand. See
`CLAUDE.md` and the API repo's `docs/SDK_SYNC.md` for the release process.

## License

MIT
