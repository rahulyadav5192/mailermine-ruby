# Analytics and logs

Full example: [`examples/analytics.rb`](../examples/analytics.rb).

## Account analytics

Every method takes optional filters as keywords or a Hash:

```ruby
range = { from: "2026-12-01", to: "2026-12-24" } # YYYY-MM-DD

totals = client.analytics.messages(range).data[:totals]
totals[:delivered]
```

| Method | Returns |
|---|---|
| `messages` | `totals` (sent, delivered, opened, clicked, bounced, complained), `by_status`, `daily` |
| `engagement` | open/click counts and rates, by tracking domain |
| `campaigns` | per-campaign performance |
| `domains` | per sending domain |
| `projects` | per project |
| `providers` | per delivery provider |
| `overview` | dashboard summary |
| `deliveries`, `opens`, `clicks`, `bounces`, `complaints`, `unsubscribes`, `usage` | one slice each |
| `activity` | recent events (a Collection) |

Pass `campaign:` to narrow a slice to one campaign; the SDK then reads that campaign's
analytics:

```ruby
client.analytics.opens(campaign: campaign_id)
```

## Delivery logs

`messages` and `emails.list` read the same delivery log.

```ruby
client.messages.list(status: "delivered", per_page: 100)
client.messages.search("ada@example.com")
client.messages.get(message_id)
client.messages.timeline(message_id)
```

## Events

Every state change (queued, sent, delivered, opened, clicked, bounced, ...) is an event.

```ruby
client.events.list(event_type: "email.bounced", from: "2026-12-01", per_page: 100)
client.events.list(campaign_id: campaign_id) # campaign_id/message_id are accepted as aliases
client.events.get(event_id)
client.events.timeline(message_id)
```

To react to events as they happen, use [webhooks](webhooks.md) instead of polling.
