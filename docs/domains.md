# Domains

You can send only from domains you have verified. Verification proves you own the domain
and sets up DKIM and SPF so mailbox providers trust your email. Full example:
[`examples/domains.rb`](../examples/domains.rb).

## Add a domain

Use a subdomain such as `mail.acme.com` so your sending reputation is separate from your
main domain's.

```ruby
domain = client.domains.create(domain: "mail.acme.com").data
```

## Publish the DNS records

```ruby
client.domains.dns_records(domain[:id]).data.each do |record|
  puts [record[:record_type], record[:record_name], record[:record_value], record[:purpose]].join("  ")
end
```

Add each record at your DNS provider exactly as shown. `dns_records` reads the records from
the domain (`domains.get`), so it costs one request.

## Verify

DNS changes take from a few minutes to a few hours to propagate. Then:

```ruby
result = client.domains.verify(domain[:id]).data
if result[:verified]
  puts "ready to send"
else
  puts result.values_at(:dkim_status, :spf_status, :verification_error).inspect
end
```

`status` returns a compact summary (`status`, `verification_status`, `dkim_status`,
`tracking_status`, `verification_error`) without running a new DNS check:

```ruby
client.domains.status(domain_id).data
```

## List and delete

```ruby
client.domains.list.each { |d| puts "#{d[:domain]} #{d[:status]}" }
client.domains.delete(domain_id)
```

Deleting a domain stops all sending from it.
