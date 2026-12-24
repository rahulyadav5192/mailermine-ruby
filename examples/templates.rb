# frozen_string_literal: true

# Creates a template with variables, previews it, sends a test, then sends a
# real email from it.

require "mailermine"

client = MailerMine::Client.new

template = client.templates.create(
  name: "Password reset",
  subject: "Reset your password, {{first_name}}",
  html: '<p>Hi {{first_name}}, <a href="{{reset_url}}">reset your password</a>.</p>',
  text: "Hi {{first_name}}, reset your password: {{reset_url}}"
)
template_id = template.data[:id]
variables = { first_name: "Ada", reset_url: "https://acme.com/reset/abc" }

preview = client.templates.preview(template_id, variables: variables)
puts "rendered subject: #{preview.data[:subject]}"

client.templates.test(template_id, to: "qa@acme.com", variables: variables)

sent = client.emails.send(
  from: "Acme <security@acme.com>",
  to: "ada@example.com",
  template_id: template_id,
  variables: variables
)
puts "sent from template: #{sent.data[:uuid]}"
