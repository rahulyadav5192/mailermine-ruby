# Templates

Templates keep your email content out of your code. Placeholders such as `{{first_name}}`
are filled from `variables` when you send. Full example:
[`examples/templates.rb`](../examples/templates.rb).

## Create

```ruby
template = client.templates.create(
  name: "Password reset",
  subject: "Reset your password, {{first_name}}",
  html: '<p>Hi {{first_name}}, <a href="{{reset_url}}">reset it here</a>.</p>',
  text: "Hi {{first_name}}, reset it here: {{reset_url}}",
  tags: ["auth"]
).data
```

## Preview and test

```ruby
variables = { first_name: "Ada", reset_url: "https://acme.com/r/abc" }

preview = client.templates.preview(template[:id], variables: variables).data
puts preview[:subject], preview[:html]

# Sends a real test email. `email:` works as an alias of `to:`.
client.templates.test(template[:id], to: "qa@acme.com", variables: variables)
```

## Send

```ruby
client.emails.send(
  from: "Acme <security@acme.com>",
  to: "ada@example.com",
  template_id: template[:id],
  variables: variables
)
```

## Manage

```ruby
client.templates.list(search: "reset")
client.templates.get(id)
client.templates.update(id, subject: "New subject")
client.templates.duplicate(id, name: "Password reset v2")
client.templates.delete(id)
```
