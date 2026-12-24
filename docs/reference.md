# API reference

Methods that take `params = nil, **attributes` (or `**query`) accept keywords or a Hash
with the API's snake_case field names; both are merged. List methods return a
`MailerMine::Collection` (Enumerable, with `pagination`); the others return a
`MailerMine::Response` (`data`, `message`, `success?`, `rate_limit`, `raw`, `[]`). Hashes
in `data` have symbol keys.

Field names and values match the [HTTP API reference](https://mailermine.com/developers/docs).

Module-level: `MailerMine.api_key=`, `MailerMine.client_options=`, `MailerMine.configure`,
`MailerMine.client`, `MailerMine::Webhooks.verify`, `MailerMine::Webhooks.verify_headers`,
`MailerMine::Mailer` (ActionMailer delivery method), `MailerMine::Scopes`,
`MailerMine::ScopePresets`, `MailerMine::WebhookEvents`, and the enums in
`MailerMine::Generated` (`MESSAGE_STATUS`, `CAMPAIGN_STATUS`, `SUPPRESSION_REASON`, ...).

## client.emails

| Method |
|---|
| `send(params = nil, idempotency_key: nil, **attributes)` |
| `list(params = nil, **query)` |
| `get(message_id)` |
| `events(message_id)` |

## client.projects

| Method |
|---|
| `create(params = nil, **attributes)` |
| `list(params = nil, **query)` |
| `get(project_id)` |
| `update(project_id, params = nil, **attributes)` |
| `delete(project_id)` |

## client.api_keys

| Method |
|---|
| `create(project_id, params = nil, **attributes)` |
| `list(project_id, params = nil, **query)` |
| `get(project_id, api_key_id)` |
| `update(project_id, api_key_id, params = nil, **attributes)` |
| `delete(project_id, api_key_id)` |
| `rotate(project_id, api_key_id)` |
| `reveal(project_id, api_key_id)` |

## client.domains

| Method |
|---|
| `create(params = nil, **attributes)` |
| `list(params = nil, **query)` |
| `get(domain_id)` |
| `verify(domain_id)` |
| `dns_records(domain_id)` |
| `status(domain_id)` |
| `delete(domain_id)` |

## client.templates

| Method |
|---|
| `create(params = nil, **attributes)` |
| `list(params = nil, **query)` |
| `get(template_id)` |
| `update(template_id, params = nil, **attributes)` |
| `preview(template_id, params = nil, **attributes)` |
| `duplicate(template_id, params = nil, **attributes)` |
| `test(template_id, params = nil, **attributes)` |
| `delete(template_id)` |

## client.contacts

| Method |
|---|
| `create(params = nil, **attributes)` |
| `upsert(params = nil, **attributes)` |
| `list(params = nil, **query)` |
| `get(contact_id)` |
| `update(contact_id, params = nil, **attributes)` |
| `delete(contact_id)` |
| `search(query, params = nil, **options)` |
| `identify(email)` |
| `subscribe(contact_id)` |
| `unsubscribe(contact_id)` |

## client.lists

| Method |
|---|
| `create(params = nil, **attributes)` |
| `list(params = nil, **query)` |
| `get(list_id)` |
| `update(list_id, params = nil, **attributes)` |
| `delete(list_id)` |
| `add_contact(list_id, contact_ids)` |
| `remove_contact(list_id, contact_ids)` |

## client.segments

| Method |
|---|
| `create(params = nil, **attributes)` |
| `list(params = nil, **query)` |
| `get(segment_id)` |
| `update(segment_id, params = nil, **attributes)` |
| `delete(segment_id)` |
| `preview(segment_id = nil, rules = nil)` |

## client.tags

| Method |
|---|
| `create(params = nil, **attributes)` |
| `list(params = nil, **query)` |
| `get(tag_id)` |
| `update(tag_id, params = nil, **attributes)` |
| `delete(tag_id)` |
| `assign(contact_ids:, tag_ids:)` |
| `remove(contact_ids:, tag_ids:)` |

## client.audiences

| Method |
|---|
| `create(params = nil, **attributes)` |
| `list(params = nil, **query)` |
| `get(source, audience_id)` |
| `update(source, audience_id, params = nil, **attributes)` |
| `delete(source, audience_id)` |
| `contacts(source, audience_id, params = nil, **query)` |
| `add_contacts(audience_id, contact_ids)` |
| `remove_contacts(audience_id, contact_ids)` |

## client.campaigns

| Method |
|---|
| `create(params = nil, **attributes)` |
| `list(params = nil, **query)` |
| `get(campaign_id)` |
| `update(campaign_id, params = nil, **attributes)` |
| `delete(campaign_id)` |
| `duplicate(campaign_id, params = nil, **attributes)` |
| `archive(campaign_id)` |
| `restore(campaign_id)` |
| `set_subject(campaign_id, subject)` |
| `set_sender(campaign_id, sender = nil, from_name = nil, **options)` |
| `set_reply_to(campaign_id, reply_to)` |
| `set_preheader(campaign_id, preheader)` |
| `set_template(campaign_id, template_id)` |
| `recipient_count(campaign_id)` |
| `preview_recipients(campaign_id)` |
| `validate(campaign_id)` |
| `mark_ready(campaign_id)` |
| `send(campaign_id)` |
| `schedule(campaign_id, send_immediately: false, scheduled_at: nil, timezone: "UTC")` |
| `reschedule(campaign_id, **options)` |
| `unschedule(campaign_id, timezone: nil)` |
| `send_now(campaign_id, timezone: "UTC")` |
| `cancel_schedule(campaign_id)` |
| `pause(campaign_id)` |
| `resume(campaign_id)` |
| `cancel(campaign_id)` |
| `preview(campaign_id)` |
| `render(campaign_id)` |
| `status(campaign_id)` |
| `progress(campaign_id)` |
| `analytics(campaign_id)` |
| `opens(campaign_id)` |
| `clicks(campaign_id)` |
| `bounces(campaign_id)` |
| `complaints(campaign_id)` |
| `unsubscribes(campaign_id)` |
| `deliveries(campaign_id)` |
| `delivery(campaign_id)` |
| `links(campaign_id)` |
| `events(campaign_id)` |
| `activity(campaign_id)` |
| `timeline(campaign_id)` |
| `recipients(campaign_id, params = nil, **query)` |
| `add_segment(campaign_id, segment_id)` |
| `add_audience(campaign_id, audience_id)` |
| `remove_audience(campaign_id)` |
| `remove_segment(campaign_id)` |

## client.analytics

| Method |
|---|
| `overview(params = nil, **filters)` |
| `deliveries(params = nil, **filters)` |
| `opens(params = nil, **filters)` |
| `clicks(params = nil, **filters)` |
| `bounces(params = nil, **filters)` |
| `complaints(params = nil, **filters)` |
| `unsubscribes(params = nil, **filters)` |
| `usage(params = nil, **filters)` |
| `activity(params = nil, **filters)` |
| `messages(params = nil, **filters)` |
| `engagement(params = nil, **filters)` |
| `campaigns(params = nil, **filters)` |
| `domains(params = nil, **filters)` |
| `projects(params = nil, **filters)` |
| `providers(params = nil, **filters)` |

## client.events

| Method |
|---|
| `list(params = nil, **query)` |
| `get(event_id)` |
| `timeline(message_id)` |
| `history(message_id)` |
| `message(message_id)` |

## client.messages

| Method |
|---|
| `list(params = nil, **query)` |
| `get(message_id)` |
| `search(query, params = nil, **options)` |
| `filter(params = nil, **query)` |
| `events(message_id)` |
| `timeline(message_id)` |

## client.webhooks

| Method |
|---|
| `create(params = nil, **attributes)` |
| `list(params = nil, **query)` |
| `get(webhook_id)` |
| `update(webhook_id, params = nil, **attributes)` |
| `delete(webhook_id)` |
| `test(webhook_id, params = nil, **attributes)` |
| `rotate_secret(webhook_id)` |
| `enable(webhook_id)` |
| `disable(webhook_id)` |
| `deliveries(webhook_id, params = nil, **query)` |
| `delivery(delivery_id)` |
| `logs(webhook_id, params = nil, **query)` |
| `failures(webhook_id, params = nil, **query)` |
| `replay(webhook_id, params = nil, **attributes)` |
| `retry(delivery_id)` |
| `verify(payload, signature, secret, timestamp = nil, tolerance = DEFAULT_TOLERANCE_SECONDS)` |
| `verify_headers(payload, headers, secret, tolerance = DEFAULT_TOLERANCE_SECONDS)` |

## client.suppressions

| Method |
|---|
| `list(params = nil, **query)` |
| `get(suppression_id)` |
| `add(params = nil, **attributes)` |
| `remove(suppression_id)` |
| `restore(suppression_id)` |
| `check(email)` |

## client.imports

| Method |
|---|
| `list()` |
| `create(file:, filename: nil)` |
| `status(import_id)` |
| `configure(import_id, params = nil, **attributes)` |
| `start(import_id)` |
| `cancel(import_id)` |

## client.exports

| Method |
|---|
| `create(params = nil, **attributes)` |
| `status(export_id)` |
| `download(export_id)` |
174 174
