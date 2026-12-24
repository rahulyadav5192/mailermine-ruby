# Suppressions

MailerMine never sends to a suppressed address. Hard bounces, spam complaints and
unsubscribes are added automatically; you can add addresses yourself too.

Reasons: `bounce`, `complaint`, `unsubscribe`, `manual`.

```ruby
# Before importing a list or sending something important:
check = client.suppressions.check("ada@example.com").data
puts "suppressed: #{check[:suppression][:reason]}" if check[:suppressed]

client.suppressions.add(email: "legal-hold@example.com", reason: "manual", notes: "Requested by legal")
client.suppressions.list(reason: "bounce", per_page: 100)
client.suppressions.restore(suppression_id) # allow sending again
client.suppressions.remove(suppression_id)
```

`check` raises `ArgumentError` for a malformed address without making a request.
Only restore an address after a bounce or complaint if you're sure it's valid and the
person wants your email: sending to bad addresses hurts your domain's reputation.
