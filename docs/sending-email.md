# Sending email

`client.emails.send` queues one email. It returns as soon as MailerMine accepts it;
delivery happens in the background. Full example:
[`examples/send_email.rb`](../examples/send_email.rb).

```ruby
response = client.emails.send(
  from: "Acme <hello@acme.com>",
  to: ["ada@example.com"],          # a single string works too
  cc: ["accounts@example.com"],
  bcc: ["archive@acme.com"],
  reply_to: "support@acme.com",
  subject: "Your invoice",
  html: "<p>Your invoice is attached.</p>",
  text: "Your invoice is attached.",
  tags: %w[billing invoice],
  metadata: { invoice_id: "inv_42", customer_id: 1042 },
  headers: { "X-Entity-Ref-ID" => "inv_42" }
)
response.data[:uuid]   # => "9b1c…"
response[:status]      # => "queued"
```

| Field | Notes |
|---|---|
| `from` | `"Name <email@domain>"` or `"email@domain"`. The domain must be verified. |
| `to`, `cc`, `bcc` | One address or an array. |
| `subject`, `html`, `text` | Required unless you send a template. Always include `text`: it helps deliverability. |
| `reply_to` | Where replies go. |
| `tags` | Labels you can filter logs and analytics by. |
| `metadata` | Your own key/values. Returned in logs and in every webhook for this email. |
| `headers` | Custom headers. Needs the custom-headers capability on your plan. |
| `tracking` | Per-email open/click tracking override, below. |
| `attachments` | Base64 content, below. |
| `template_id`, `variables` | Send a stored template instead of `subject`/`html`/`text`. |

## Templates

```ruby
client.emails.send(
  from: "Acme <hello@acme.com>",
  to: "ada@example.com",
  template_id: "tmpl_uuid",
  variables: { first_name: "Ada", reset_url: "https://acme.com/r/abc" }
)
```

See [Templates](templates.md) to create and preview them.

## Attachments

```ruby
attachments: [{
  filename: "invoice.pdf",
  content: [File.binread("invoice.pdf")].pack("m0"), # strict Base64, same as Base64.strict_encode64
  content_type: "application/pdf" # optional; guessed from the extension
}]
```

Attachment count and size limits depend on your plan; going over raises
`MailerMine::ValidationError`.

## Open and click tracking

Tracking defaults to your project settings. Override it for one email, for example to keep
a password-reset link untracked:

```ruby
client.emails.send(..., tracking: { opens: false, clicks: false })
```

## Idempotency

Every `send` carries an `Idempotency-Key` header. If you don't pass one, the SDK generates
a UUID and **reuses it for its own retries**, so a timeout followed by a retry never sends
twice.

Your own retries (a job re-running, a user double-clicking) are a different call, so pass
a key derived from the thing you're sending:

```ruby
client.emails.send(
  from: "Acme <hello@acme.com>",
  to: order.email,
  template_id: RECEIPT_TEMPLATE_ID,
  variables: { order_id: order.id },
  idempotency_key: "order-#{order.id}-receipt" # not sent as an email field
)
```

How the API treats a repeated key (per project, for 24 hours):

- Same key, same body: the original response is returned again (with an
  `Idempotent-Replayed: true` header) and no second email is sent.
- Same key, different body: `MailerMine::ValidationError` (422).
- Same key while the first request is still running: `MailerMine::ApiError` with status 409.

Keys can be up to 255 characters; an empty or longer key raises `ArgumentError`.

## Delivery status

`send` tells you the email was accepted, not delivered. To follow it:

```ruby
client.emails.get(uuid)[:status]
client.emails.events(uuid).each do |event|
  puts "#{event[:event_type]} at #{event[:occurred_at]}" # queued → sent → delivered → opened
end
```

Statuses: `queued`, `held` (anti-abuse review), `sending`, `sent`, `delivered`,
`deferred`, `bounced`, `complained`, `rejected`, `failed`
(`MailerMine::Generated::MESSAGE_STATUS`). Opens and clicks are events, not statuses. In production, use
[webhooks](webhooks.md) rather than polling.

## Listing sent email

```ruby
client.emails.list(status: "bounced", from: "2026-12-01", to: "2026-12-24", per_page: 50)
```

More filters and search: [Analytics and logs](analytics.md#delivery-logs).
