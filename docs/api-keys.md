# Projects and API keys

A **project** is a workspace with its own domains, templates, logs and keys (for example
"production" and "staging"). Every **API key** belongs to one project. Full example:
[`examples/api_keys.rb`](../examples/api_keys.rb).

## Scoped keys

Give each app the narrowest key it needs. If a key leaks, it can only do what its scopes
allow.

```ruby
key = client.api_keys.create(project_id, name: "checkout-service",
                                         scopes: MailerMine::ScopePresets::SENDING_ONLY).data
secret = key[:secret] # returned only on create and rotate: store it now
```

| Preset (`MailerMine::ScopePresets`) | Scopes |
|---|---|
| `SENDING_ONLY` | `emails.send` |
| `SENDING_AND_LOGS` | `emails.send`, `emails.read`, `events.read`, `analytics.read` |
| `MARKETING` | `contacts.read`, `contacts.write`, `campaigns.read`, `campaigns.write`, `templates.read`, `analytics.read` |

Individual constants in `MailerMine::Scopes`: `EMAILS_SEND`, `EMAILS_READ`,
`DOMAINS_READ`, `DOMAINS_WRITE`, `TEMPLATES_READ`, `TEMPLATES_WRITE`, `CONTACTS_READ`,
`CONTACTS_WRITE`, `CAMPAIGNS_READ`, `CAMPAIGNS_WRITE`, `ANALYTICS_READ`, `BILLING_READ`,
`WEBHOOKS_READ`, `WEBHOOKS_WRITE`, `SUPPRESSIONS_READ`, `SUPPRESSIONS_WRITE`,
`EVENTS_READ`, `PROJECTS_READ`, `PROJECTS_WRITE`, `API_KEYS_READ`, `API_KEYS_WRITE`,
`ADMIN` (everything). `MailerMine::Scopes::ALL` lists them.

A key without the scope an endpoint needs raises `MailerMine::MissingScopeError`;
`missing_scopes` lists what's missing.

## Rotate and revoke

```ruby
client.api_keys.rotate(project_id, key_id)               # new secret, same ID and scopes
client.api_keys.update(project_id, key_id, status: "disabled")
client.api_keys.delete(project_id, key_id)
client.api_keys.list(project_id)                         # masked keys, last used time
```

Managing keys needs a key with `api_keys.write` (or `admin`).

## Projects

```ruby
project = client.projects.create(name: "Staging", environment: "staging",
                                 default_sender: "Acme Staging <hello@staging.acme.com>").data
client.projects.list
client.projects.update(project[:id], name: "Staging (EU)")
client.projects.delete(project[:id])
```
