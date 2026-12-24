# Changelog

All notable changes to the `mailermine` gem are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this
project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.3.0] - 2026-12-24

First release. The version matches the feature level of the Node, Python and PHP SDKs
(1.3.0), so the same version number means the same API coverage across SDKs.

### Added

- Guides in `docs/` (Rails, configuration, sending, domains, templates, contacts,
  campaigns, analytics, webhooks, suppressions, API keys, errors, troubleshooting,
  reference) and runnable scripts in `examples/`, which the test suite executes.
- `MailerMine::Client.new` reads `MAILERMINE_API_KEY` and `MAILERMINE_BASE_URL` when
  `api_key` / `base_url` aren't given (as the Python SDK does), so Rails apps only need the
  environment variable and `delivery_method = :mailermine`.
- Body-less POST/PUT/PATCH requests are sent with `Content-Type: application/json`
  instead of Net::HTTP's default form encoding (which also printed a warning).
- No dependency on the `base64` gem (not a default gem from Ruby 3.4): attachments in
  `MailerMine::Mailer` are encoded with `Array#pack("m0")`.
- All 18 resources and 174 methods of `@mailermine/node`, checked by a parity test.
- Operation table and enums generated from the API's `openapi.json` by
  `scripts/generate.rb` (deterministic; standard library only).
- Retries with exponential backoff and jitter: 429 always (unless `Retry-After` exceeds
  `max_retry_delay`); 502/503/504 and network errors only for GET/HEAD/OPTIONS/PUT/DELETE or
  requests with an `Idempotency-Key`.
- Automatic `Idempotency-Key` (UUID v4) on `POST /emails`, reused across retries;
  `idempotency_key:` to set your own.
- Exceptions `AuthenticationError`, `PlanError`, `MissingScopeError` (a `PlanError`),
  `NotFoundError`, `ValidationError`, `RateLimitError`, all `ApiError`s with `retryable?`
  and rate-limit state.
- `Client#rate_limit` with the latest `X-RateLimit-*` headers.
- `MailerMine::Webhooks.verify` / `.verify_headers` for the `"{timestamp}.{body}"`
  HMAC-SHA256 scheme, with replay protection and the legacy `X-Relay-*` headers.
- `MailerMine::Mailer`: an ActionMailer delivery method (`:mailermine`, registered by a
  Railtie) that also works with the `mail` gem.
- `MailerMine.configure` / `MailerMine.client` for a shared, globally configured client.
- Scope constants and presets, webhook event constants.
