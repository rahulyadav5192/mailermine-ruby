# Campaigns

A campaign sends one template to an audience, now or at a scheduled time. Full example:
[`examples/campaign.rb`](../examples/campaign.rb).

Statuses: `draft`, `ready`, `scheduled`, `sending`, `paused`, `completed`, `cancelled`,
`failed`, `archived` (`MailerMine::Generated::CAMPAIGN_STATUS`).

## Build

```ruby
campaign = client.campaigns.create(
  name: "December newsletter",
  subject: "What's new in December",
  preview_text: "Three features and a discount",
  from_name: "Acme",
  from_email: "news@acme.com",
  reply_to: "hello@acme.com",
  template_uuid: template_id,
  segment_uuid: segment_id
).data
id = campaign[:uuid]
```

`create` creates the draft with the name and then applies the other fields, so it makes two
requests. Each field also has a helper:

```ruby
client.campaigns.set_subject(id, "New subject")
client.campaigns.set_sender(id, "news@acme.com", "Acme")
client.campaigns.set_reply_to(id, "hello@acme.com") # nil clears it
client.campaigns.set_preheader(id, nil)
client.campaigns.set_template(id, template_id)
client.campaigns.add_segment(id, segment_id) # or add_audience
client.campaigns.remove_segment(id)
```

## Check before sending

```ruby
client.campaigns.recipient_count(id)[:count]
client.campaigns.preview_recipients(id)
client.campaigns.preview(id).data            # rendered subject, html, text
check = client.campaigns.validate(id).data
puts check[:errors], check[:warnings] unless check[:valid]
client.campaigns.mark_ready(id)
```

## Send or schedule

```ruby
client.campaigns.send(id) # now

client.campaigns.schedule(id, scheduled_at: Time.utc(2026, 12, 27, 9), timezone: "Europe/London") # default UTC
client.campaigns.reschedule(id, scheduled_at: Time.now + 86_400)
client.campaigns.unschedule(id)   # clears the schedule
client.campaigns.send_now(id)     # schedule for immediate send
client.campaigns.cancel_schedule(id)
```

`scheduled_at` takes a `Time` (sent as ISO 8601) or a string.

## Control a running campaign

```ruby
client.campaigns.pause(id)
client.campaigns.resume(id)
client.campaigns.cancel(id)
client.campaigns.progress(id).data # queued_count, sent_count, failed_count, completion_percentage
```

## Measure

```ruby
stats = client.campaigns.analytics(id).data
puts format("%d delivered, %.1f%% opened, %.1f%% clicked", stats[:delivered], stats[:openRate], stats[:clickRate])

client.campaigns.links(id).each { |link| puts "#{link[:destination_url]} #{link[:clicks]}" }
client.campaigns.recipients(id, status: "bounced")
client.campaigns.timeline(id)
```

Campaign analytics keys are camelCase (`openRate`, `uniqueClicks`), as the API returns
them. `opens`, `clicks`, `bounces`, `complaints`, `unsubscribes`, `deliveries` and
`delivery` each return one slice of the analytics.

## Housekeeping

```ruby
client.campaigns.duplicate(id, include_schedule: false)
client.campaigns.archive(id) # status becomes "archived"
client.campaigns.delete(id)  # moves it to the trash
client.campaigns.restore(id) # brings a deleted campaign back
```
