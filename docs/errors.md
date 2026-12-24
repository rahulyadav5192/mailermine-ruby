# Errors, retries and rate limits

Full example: [`examples/errors.rb`](../examples/errors.rb).

## Exception classes

Every API failure raises `MailerMine::ApiError` or a subclass. All inherit from
`MailerMine::Error < StandardError`.

| Status | Exception | Extra |
|---|---|---|
| 401 | `MailerMine::AuthenticationError` | |
| 403 + `errors.scope` | `MailerMine::MissingScopeError` (a `PlanError`) | `missing_scopes` |
| 403 | `MailerMine::PlanError` | |
| 404 | `MailerMine::NotFoundError` | |
| 422 | `MailerMine::ValidationError` | `errors` (`{"to" => ["..."]}`) |
| 429 | `MailerMine::RateLimitError` | `retry_after` (seconds or nil) |
| other | `MailerMine::ApiError` | |
| network error, timeout | `MailerMine::ApiError` with `status == 0` | `cause` is the original exception |

Every `ApiError` has `message`, `status`, `body` (the decoded error body), `rate_limit`
and `retryable?`.

```ruby
begin
  client.emails.send(params)
rescue MailerMine::ValidationError => e
  e.errors.each { |field, messages| logger.warn("#{field}: #{messages.join(', ')}") }
rescue MailerMine::MissingScopeError => e # rescue before PlanError
  logger.error("API key needs: #{e.missing_scopes.join(', ')}")
rescue MailerMine::RateLimitError => e
  SendEmailJob.set(wait: (e.retry_after || 60).seconds).perform_later(params)
rescue MailerMine::ApiError => e
  raise if e.retryable? # let your job system retry 429/5xx
  logger.error("#{e.status}: #{e.message}")
end
```

Arguments the SDK can reject before sending (missing IDs, an empty ID list, a malformed
email in `suppressions.check`, a bad idempotency key, invalid client options) raise
`ArgumentError`.

## Retries

The SDK retries automatically, up to `max_retries` times (default 2):

| Failure | Retried? |
|---|---|
| 429 Too Many Requests | Always, waiting for `Retry-After`. If that is longer than `max_retry_delay`, the `RateLimitError` is raised instead. |
| 502, 503, 504 | Only for GET, HEAD, OPTIONS, PUT and DELETE, or when the request has an `Idempotency-Key` (every `emails.send` does). |
| Network errors and timeouts | Same rule as 502/503/504. |
| Anything else (4xx, 500) | Never. |

Backoff is exponential: 0.5s, 1s, 2s, ... plus up to 0.25s of jitter, capped by
`max_retry_delay`. POSTs other than `emails.send` are not retried after a 5xx or network
error, because repeating them could create duplicates.

`retryable?` (alias `is_retryable`) is true for 429 and 5xx responses: the same request
may succeed later. For network errors (`status == 0`) it is false; decide from `cause`.

## Rate limits

Every response carries `X-RateLimit-Limit`, `X-RateLimit-Remaining` and
`X-RateLimit-Reset`. The client keeps the latest values:

```ruby
if (limit = client.rate_limit)
  puts limit.limit, limit.remaining, limit.resets_at, limit.seconds_until_reset
end
```

The same object is on every `Response` and `ApiError` (`rate_limit`). Limits depend on your
plan; see [rate limits](https://mailermine.com/developers/docs/rate-limits).

To send in bulk, spread requests out (a job queue with a concurrency limit) or use
[campaigns](campaigns.md) rather than calling `emails.send` in a tight loop.
