# MailerMine Ruby SDK documentation

Guides for the [`mailermine`](https://rubygems.org/gems/mailermine) gem. The longer code
lives in [`examples/`](../examples); a test runs every example against a fake API on each
change, so they stay correct.

| Guide | What it covers |
|---|---|
| [Installation](installation.md) | Gem setup, Ruby versions, first API key |
| [Quick start](quick-start.md) | Send your first email in five minutes |
| [Rails](rails.md) | ActionMailer delivery method, webhooks controller, background jobs |
| [Configuration](configuration.md) | API keys, environment variables, timeouts, retries, global client |
| [Sending email](sending-email.md) | HTML/text, templates, attachments, tracking, idempotency, delivery status |
| [Domains](domains.md) | Adding a sending domain, DNS records, verification |
| [Templates](templates.md) | Creating, previewing, testing and sending templates |
| [Contacts and audiences](contacts.md) | Contacts, lists, tags, segments, audiences, CSV import and export |
| [Campaigns](campaigns.md) | Building, validating, scheduling, controlling and measuring campaigns |
| [Analytics and logs](analytics.md) | Account analytics, delivery logs, events, message timelines |
| [Webhooks](webhooks.md) | Endpoints, signature verification, deliveries, replays |
| [Suppressions](suppressions.md) | Bounces, complaints, unsubscribes and manual blocks |
| [Projects and API keys](api-keys.md) | Workspaces, scoped keys, rotation |
| [Errors, retries and rate limits](errors.md) | Exception classes, what is retried, rate-limit headers |
| [Troubleshooting](troubleshooting.md) | Common problems and how to fix them |
| [API reference](reference.md) | Every method of every resource |

Also see the [README](../README.md), the [CHANGELOG](../CHANGELOG.md) and the
[HTTP API reference](https://mailermine.com/developers/docs).
