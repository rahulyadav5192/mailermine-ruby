# Quick start

This sends one email and then checks whether it was delivered.

```ruby
require "mailermine"

client = MailerMine::Client.new # reads MAILERMINE_API_KEY

sent = client.emails.send(
  from: "Acme <hello@acme.com>", # a verified domain
  to: "user@example.com",
  subject: "Welcome to Acme",
  html: "<p>Thanks for signing up.</p>",
  text: "Thanks for signing up."
)
puts "queued #{sent.data[:uuid]}"

status = client.emails.get(sent.data[:uuid])
puts "status: #{status[:status]}" # queued, sending, sent, delivered, bounced, ...
```

```bash
MAILERMINE_API_KEY=mailermine_... ruby send.rb
```

## What just happened

- `send` returned once MailerMine **accepted** the email (HTTP 202). Delivery happens in
  the background, so the first status is usually `queued`.
- The SDK attached an `Idempotency-Key`, so if the network failed and the SDK retried,
  the email would still be sent once. See [Sending email](sending-email.md#idempotency).
- Every call returns a `MailerMine::Response`: `data` (Hashes with symbol keys),
  `message`, `success?`, `rate_limit` and `raw` (the JSON body). `response[:key]` is short
  for `response.data[:key]`.

## Next steps

- Using Rails? Send your existing mailers through MailerMine: [Rails](rails.md).
- React to delivery, bounces and clicks as they happen: [Webhooks](webhooks.md).
- Handle failures properly: [Errors, retries and rate limits](errors.md).
