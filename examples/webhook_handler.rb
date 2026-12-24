# frozen_string_literal: true

# A Rack endpoint that verifies MailerMine webhook signatures and reacts to
# bounces and complaints. Mount it from config.ru:
#
#   require_relative "examples/webhook_handler"
#   run WebhookHandler.new(ENV.fetch("MAILERMINE_WEBHOOK_SECRET"))
#
# In Rails, see docs/rails.md for the controller version.

require "json"
require "mailermine"

class WebhookHandler
  def initialize(secret)
    @secret = secret
  end

  def call(env)
    # Verify the raw bytes: re-encoding the JSON first breaks the signature.
    body = env["rack.input"].read
    return [401, {}, ["invalid signature"]] unless MailerMine::Webhooks.verify_headers(body, env, @secret)

    event = JSON.parse(body)
    case event["type"]
    when MailerMine::WebhookEvents::EMAIL_BOUNCED, MailerMine::WebhookEvents::EMAIL_COMPLAINED
      warn "stop emailing #{event.dig('email', 'to')} (#{event['type']})"
    when MailerMine::WebhookEvents::EMAIL_CLICKED
      warn "#{event.dig('email', 'to')} clicked #{event.dig('click', 'url')}"
    end
    # Reply 2xx quickly; do slow work in a background job. Non-2xx replies are retried.
    [204, {}, []]
  end
end
