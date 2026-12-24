# Webhooks

MailerMine POSTs a JSON event to your endpoint when an email is delivered, bounces, is
opened, and so on. Examples: the Rack handler in
[`examples/webhook_handler.rb`](../examples/webhook_handler.rb) and the Rails controller
in [Rails](rails.md#receiving-webhooks).

## Create an endpoint

```ruby
hook = client.webhooks.create(
  name: "Production",
  url: "https://api.acme.com/webhooks/mailermine",
  subscribed_events: [
    MailerMine::WebhookEvents::EMAIL_DELIVERED,
    MailerMine::WebhookEvents::EMAIL_BOUNCED,
    MailerMine::WebhookEvents::EMAIL_COMPLAINED
  ]
).data
secret = hook[:signing_secret] # shown only now and after rotate_secret: store it
```

## Verify every request

Each delivery is signed with HMAC-SHA256 over `"{timestamp}.{raw body}"`, sent in the
`X-MailerMine-Signature` (`sha256=<hex>`) and `X-MailerMine-Timestamp` headers.

```ruby
# Rails: request.headers; Rack: the env Hash; or any Hash of headers (any casing).
if MailerMine::Webhooks.verify_headers(raw_body, headers, secret)
  event = JSON.parse(raw_body)
  # event["id"], event["type"], event["email"]["to"], event["email"]["metadata"], event["click"], event["open"]
end
```

- Verify the **raw** body (`request.raw_post` in Rails, `env["rack.input"].read` in Rack).
  Parsing and re-encoding the JSON changes it and breaks the signature.
- Signatures older than 5 minutes are rejected (replay protection). Pass a tolerance in
  seconds as the last argument: `verify_headers(body, headers, secret, 600)`; `0`
  disables the check.
- `MailerMine::Webhooks.verify(body, signature, secret, timestamp)` takes the values
  directly.
- Legacy `X-Relay-Signature` / `X-Relay-Timestamp` headers are still accepted.
- Comparison is constant-time.

## Respond fast, deduplicate

Return a 2xx within a few seconds and do slow work in a background job. Failed deliveries
(non-2xx or timeout) are retried after 60s, 5m, 15m, 30m and 1h: up to six attempts. Every
attempt carries the same event, so **deduplicate on `event["id"]`**.

## Events

`MailerMine::WebhookEvents` constants:

| Email | Campaign | Other |
|---|---|---|
| `email.queued`, `email.sent`, `email.delivered`, `email.delivery_delayed`, `email.failed`, `email.bounced`, `email.complained`, `email.opened`, `email.clicked`, `email.suppressed`, `email.unsubscribed` | `campaign.created`, `campaign.scheduled`, `campaign.started`, `campaign.completed` | `contact.created`, `contact.updated`, `contact.deleted`, `domain.verified`, `project.created`, `api_key.created`, `test.webhook` |

## Manage endpoints and deliveries

```ruby
client.webhooks.test(id, event_type: "email.delivered")
client.webhooks.disable(id)
client.webhooks.enable(id)
client.webhooks.rotate_secret(id).data[:signing_secret]

client.webhooks.failures(id, per_page: 50).each do |delivery|
  puts delivery.values_at(:id, :event_type, :http_status, :attempt).join(" ")
end
client.webhooks.retry(delivery_id) # one delivery

# Re-send everything that failed during an outage:
client.webhooks.replay(id, failed_only: true, from: "2026-12-24T00:00:00Z")
```
