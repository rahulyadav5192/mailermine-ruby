# Rails

## Sending ActionMailer email through MailerMine

The gem registers a `:mailermine` delivery method. Your mailers don't change.

```ruby
# config/environments/production.rb
config.action_mailer.delivery_method = :mailermine
```

The API key comes from, in order: `mailermine_settings`, `MailerMine.api_key`, then the
`MAILERMINE_API_KEY` environment variable. With Rails credentials:

```ruby
# config/initializers/mailermine.rb
MailerMine.api_key = Rails.application.credentials.dig(:mailermine, :api_key)
```

or per environment:

```ruby
config.action_mailer.mailermine_settings = {
  api_key: Rails.application.credentials.dig(:mailermine, :api_key),
  timeout: 10,
  max_retries: 3
}
```

`mailermine_settings` accepts every [client option](configuration.md).

### What's mapped

| Mail | MailerMine |
|---|---|
| `from` (display name kept), `to`, `cc`, `bcc`, `reply_to`, `subject` | same fields |
| HTML and text parts (or a single-part body) | `html`, `text` |
| attachments, including inline | base64 `attachments` with filename and content type |
| other `X-*` headers | custom `headers` (needs the custom-headers capability on your plan) |

### MailerMine options as headers

```ruby
class ReceiptMailer < ApplicationMailer
  def receipt(order)
    mail(
      to: order.email,
      subject: "Your receipt",
      "X-MailerMine-Tags" => "billing,receipt",
      "X-MailerMine-Metadata" => { order_id: order.id }.to_json,
      "X-MailerMine-Idempotency-Key" => "receipt-#{order.id}",
      "X-MailerMine-Track-Clicks" => "false"
    )
  end
end
```

| Header | Effect |
|---|---|
| `X-MailerMine-Tags` | Comma-separated tags |
| `X-MailerMine-Metadata` | JSON object, returned in logs and webhooks |
| `X-MailerMine-Template-Id` | Send a stored template instead of the mailer's body |
| `X-MailerMine-Variables` | JSON object of template variables |
| `X-MailerMine-Idempotency-Key` | Makes the send safe to retry (strongly recommended with `deliver_later`) |
| `X-MailerMine-Track-Opens`, `X-MailerMine-Track-Clicks` | `true`/`false` per email |

These headers are consumed, not sent to the recipient. After delivery, the queued
message's UUID is on `message["X-MailerMine-Message-Id"]`.

### Background jobs

`deliver_later` works unchanged. A job that is retried after a network error could send
twice; set `X-MailerMine-Idempotency-Key` to something unique to the email (as above) and
retries are safe.

### Errors

Delivery raises the SDK's exceptions (`MailerMine::ValidationError`, ...; see
[Errors](errors.md)). With `config.action_mailer.raise_delivery_errors = false`, ActionMailer
swallows them.

### Development and test

Keep `:test` or `:letter_opener` in development and test; use `:mailermine` in staging
and production. To try MailerMine from development without real recipients, send to your
own address.

## Receiving webhooks

```ruby
# config/routes.rb
post "/webhooks/mailermine", to: "mailermine_webhooks#create"
```

```ruby
# app/controllers/mailermine_webhooks_controller.rb
class MailermineWebhooksController < ActionController::API
  def create
    payload = request.raw_post
    secret = Rails.application.credentials.dig(:mailermine, :webhook_secret)
    return head :unauthorized unless MailerMine::Webhooks.verify_headers(payload, request.headers, secret)

    event = JSON.parse(payload)
    ProcessMailermineEventJob.perform_later(event) # respond fast, work in the background
    head :no_content
  end
end
```

If the controller inherits from `ActionController::Base`, add
`skip_forgery_protection`. Deduplicate events on `event["id"]` in the job: retries resend
the same event. More in [Webhooks](webhooks.md).

## Using the client in Rails code

```ruby
# config/initializers/mailermine.rb
MailerMine.configure do |config|
  config.api_key = Rails.application.credentials.dig(:mailermine, :api_key)
  config.client_options = { timeout: 10 }
end

# anywhere
MailerMine.client.contacts.upsert(email: user.email, first_name: user.first_name)
```

`MailerMine.client` is memoized and thread-safe (Puma, Sidekiq).
