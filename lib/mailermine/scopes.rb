# frozen_string_literal: true

module MailerMine
  # API key scopes. A ".write" scope also grants the matching ".read"; ADMIN
  # grants everything; a key created without scopes has full access.
  #
  #   client.api_keys.create(project_id, name: "Mailer", scopes: MailerMine::ScopePresets::SENDING_ONLY)
  module Scopes
    EMAILS_SEND = "emails.send"
    EMAILS_READ = "emails.read"
    TEMPLATES_READ = "templates.read"
    TEMPLATES_WRITE = "templates.write"
    DOMAINS_READ = "domains.read"
    DOMAINS_WRITE = "domains.write"
    CONTACTS_READ = "contacts.read"
    CONTACTS_WRITE = "contacts.write"
    CAMPAIGNS_READ = "campaigns.read"
    CAMPAIGNS_WRITE = "campaigns.write"
    ANALYTICS_READ = "analytics.read"
    BILLING_READ = "billing.read"
    PROJECTS_READ = "projects.read"
    PROJECTS_WRITE = "projects.write"
    API_KEYS_READ = "api_keys.read"
    API_KEYS_WRITE = "api_keys.write"
    WEBHOOKS_READ = "webhooks.read"
    WEBHOOKS_WRITE = "webhooks.write"
    SUPPRESSIONS_READ = "suppressions.read"
    SUPPRESSIONS_WRITE = "suppressions.write"
    EVENTS_READ = "events.read"
    ADMIN = "admin"

    ALL = [
      EMAILS_SEND, EMAILS_READ, TEMPLATES_READ, TEMPLATES_WRITE, DOMAINS_READ, DOMAINS_WRITE,
      CONTACTS_READ, CONTACTS_WRITE, CAMPAIGNS_READ, CAMPAIGNS_WRITE, ANALYTICS_READ, BILLING_READ,
      PROJECTS_READ, PROJECTS_WRITE, API_KEYS_READ, API_KEYS_WRITE, WEBHOOKS_READ, WEBHOOKS_WRITE,
      SUPPRESSIONS_READ, SUPPRESSIONS_WRITE, EVENTS_READ, ADMIN
    ].freeze
  end

  # Ready-made scope bundles.
  module ScopePresets
    # Send email only.
    SENDING_ONLY = [Scopes::EMAILS_SEND].freeze
    # Send email and read delivery logs, events and analytics.
    SENDING_AND_LOGS = [Scopes::EMAILS_SEND, Scopes::EMAILS_READ, Scopes::EVENTS_READ, Scopes::ANALYTICS_READ].freeze
    # Manage contacts and campaigns; read templates and analytics.
    MARKETING = [
      Scopes::CONTACTS_READ, Scopes::CONTACTS_WRITE, Scopes::CAMPAIGNS_READ, Scopes::CAMPAIGNS_WRITE,
      Scopes::TEMPLATES_READ, Scopes::ANALYTICS_READ
    ].freeze
  end

  # Webhook event types.
  module WebhookEvents
    EMAIL_SENT = "email.sent"
    EMAIL_DELIVERED = "email.delivered"
    EMAIL_FAILED = "email.failed"
    EMAIL_BOUNCED = "email.bounced"
    EMAIL_COMPLAINED = "email.complained"
    EMAIL_OPENED = "email.opened"
    EMAIL_CLICKED = "email.clicked"
    EMAIL_QUEUED = "email.queued"
    EMAIL_DELIVERY_DELAYED = "email.delivery_delayed"
    EMAIL_SUPPRESSED = "email.suppressed"
    EMAIL_UNSUBSCRIBED = "email.unsubscribed"
    CAMPAIGN_CREATED = "campaign.created"
    CAMPAIGN_SCHEDULED = "campaign.scheduled"
    CAMPAIGN_STARTED = "campaign.started"
    CAMPAIGN_COMPLETED = "campaign.completed"
    CONTACT_CREATED = "contact.created"
    CONTACT_UPDATED = "contact.updated"
    CONTACT_DELETED = "contact.deleted"
    DOMAIN_VERIFIED = "domain.verified"
    PROJECT_CREATED = "project.created"
    API_KEY_CREATED = "api_key.created"
    TEST = "test.webhook"
  end
end
