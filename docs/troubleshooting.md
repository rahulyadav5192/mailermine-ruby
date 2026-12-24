# Troubleshooting

**`ArgumentError: MailerMine requires a non-empty api_key`.** No key was passed and
`MAILERMINE_API_KEY` isn't set in the process running your code (check your job workers
and containers too, not just your shell).

**`MailerMine::AuthenticationError` (401).** The key is wrong, revoked, disabled or
expired. Keys start with `mailermine_`. Check it in the dashboard under API Keys.

**`MailerMine::MissingScopeError` (403).** The key works but lacks a scope;
`missing_scopes` says which. Create a key with that scope, or use `Scopes::ADMIN` for
administration scripts.

**`MailerMine::PlanError` (403).** The feature isn't on your plan (for example custom
headers or marketing), or you've reached a plan limit.

**`MailerMine::ValidationError` (422) when sending.** Print `errors`. Common causes: the
`from` domain isn't verified, no `subject`/`html`/`text` and no `template_id`, an invalid
address, an attachment over the size limit or with a blocked extension, or an idempotency
key reused with a different body.

**The email was accepted but never arrived.** `send` returning means *queued*, not
delivered. Check `client.emails.events(uuid)`: a bounce, failure or suppression explains
it. Check the recipient with `client.suppressions.check`. Check the spam folder, and that
your domain's DKIM and SPF records are still in place (`client.domains.verify`).

**Rails mail isn't going through MailerMine.** Check
`Rails.application.config.action_mailer.delivery_method` is `:mailermine` in that
environment, and that `raise_delivery_errors` is on so failures aren't swallowed. After a
delivery, `message["X-MailerMine-Message-Id"]` holds the MailerMine UUID.

**Domain verification fails.** DNS can take hours to propagate. Compare what's published
(`dig TXT <record name>` or `dig CNAME <record name>`) with `client.domains.dns_records`.
Some DNS providers append your domain to the record name automatically; enter only the
part before your domain in that case.

**Webhook signatures never verify.** Verify the raw body (`request.raw_post`), before any
JSON parsing. Use the signing secret of *that* endpoint (each endpoint has its own;
`rotate_secret` changes it). If your server's clock is off by more than five minutes,
timestamps are rejected: fix the clock (NTP) rather than raising the tolerance.

**The same webhook event arrives twice.** Expected: deliveries are retried until your
endpoint returns 2xx in time. Deduplicate on the event `id`.

**An import finished but no contacts were added.** `field_mappings` keys must be the exact
CSV column headers, and one column must map to `email`.

**`MailerMine::ApiError` with status 0.** A network problem or timeout; `e.cause` has the
underlying exception (`Net::OpenTimeout`, `OpenSSL::SSL::SSLError`, ...). Check outbound
HTTPS access to mailermine.com and the `timeout` option.

**New API fields.** Responses are plain Hashes, so new fields appear in `data` as soon as
the API returns them.

Still stuck? Email [support@mailermine.com](mailto:support@mailermine.com) with the
message UUID or request time. For security issues, see [SECURITY.md](../SECURITY.md).
