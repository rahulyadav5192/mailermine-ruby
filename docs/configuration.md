# Configuration

```ruby
client = MailerMine::Client.new(
  api_key: "mailermine_...",         # or ENV["MAILERMINE_API_KEY"]
  timeout: 10,                       # seconds per attempt; default 30
  max_retries: 3,                    # default 2; 0 disables retries
  max_retry_delay: 10,               # seconds; longest single wait; default 30
  base_url: "https://mailermine.com/api/v1", # or ENV["MAILERMINE_BASE_URL"]
  user_agent: "checkout-service/2.1"
)
```

The key can also be the first positional argument: `MailerMine::Client.new("mailermine_...")`.

| Option | Default | Notes |
|---|---|---|
| `api_key` | `ENV["MAILERMINE_API_KEY"]` | Required one way or the other. |
| `timeout` | 30 | Seconds, for each attempt (open, read and write), not the whole call. |
| `max_retries` | 2 | Retries after the first attempt. See [what is retried](errors.md#retries). |
| `max_retry_delay` | 30 | Seconds. A `Retry-After` longer than this is not waited for: the error is raised. |
| `base_url` | `ENV["MAILERMINE_BASE_URL"]`, then `https://mailermine.com/api/v1` | Absolute http(s) URL. |
| `user_agent` | `mailermine-ruby/<version>` | Shown in your request logs. |

Invalid options raise `ArgumentError` immediately; creating a client never makes a
request. `MailerMine::VERSION` holds the gem version.

## A global client

```ruby
MailerMine.configure do |config|
  config.api_key = ENV.fetch("MAILERMINE_API_KEY")
  config.client_options = { max_retries: 3 }
end

MailerMine.client.emails.send(...)
```

Setting `MailerMine.api_key` or `client_options` again rebuilds the client.

## Threads

A client is thread-safe; share one per process (Puma, Sidekiq). Each request opens its own
HTTP connection.

## Passing parameters

Parameters use the API's snake_case names. Pass keywords, or a Hash with symbol or string
keys (handy when the data comes from JSON or params):

```ruby
client.contacts.create(email: "ada@example.com", first_name: "Ada")
client.contacts.create({ "email" => "ada@example.com", "first_name" => "Ada" })
client.contacts.create({ email: "ada@example.com" }, first_name: "Ada") # merged
```

`Time` values in queries are sent as ISO 8601; `nil` and empty strings are left out.

## Several projects or accounts

Create one client per API key:

```ruby
EU = MailerMine::Client.new(ENV.fetch("MAILERMINE_EU_KEY"))
US = MailerMine::Client.new(ENV.fetch("MAILERMINE_US_KEY"))
```
