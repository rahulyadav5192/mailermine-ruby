# Installation

```ruby
# Gemfile
gem "mailermine", "~> 1.3"
```

```bash
bundle install
# or, without Bundler:
gem install mailermine
```

```ruby
require "mailermine"
```

Bundler and Rails require it for you.

## Requirements

- Ruby **2.6** or newer (CI tests 2.7 to 3.4).
- No runtime dependencies: the gem uses only the standard library (`net/http`, `json`,
  `openssl`).
- Rails is optional. With Rails, the `:mailermine` ActionMailer delivery method is
  registered automatically; see [Rails](rails.md).

## Get an API key

1. Sign in at [mailermine.com](https://mailermine.com) and open **API Keys**.
2. Create a key. For an app that only sends email, choose the **Sending only** preset;
   see [Projects and API keys](api-keys.md) for scopes.
3. Store it in an environment variable, Rails credentials or your secret manager, never
   in source control:

```bash
export MAILERMINE_API_KEY="mailermine_..."
```

`MailerMine::Client.new` reads `MAILERMINE_API_KEY` when you don't pass a key.

## Verify a sending domain

You can only send from a domain you have verified. Add it in the dashboard or with the
SDK; see [Domains](domains.md).

Next: [Quick start](quick-start.md), or [Rails](rails.md).
