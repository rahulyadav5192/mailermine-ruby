# frozen_string_literal: true

# Builds a campaign from a template and segment, validates it, schedules it,
# and reads its analytics.
#
#   ruby examples/campaign.rb <template-id> <segment-id>

require "mailermine"

template_id, segment_id = ARGV
abort "usage: campaign.rb <template-id> <segment-id>" unless template_id && segment_id

client = MailerMine::Client.new

campaign = client.campaigns.create(
  name: "December newsletter",
  subject: "What's new in December",
  from_name: "Acme",
  from_email: "news@acme.com",
  template_uuid: template_id,
  segment_uuid: segment_id
).data
id = campaign[:uuid]

puts "recipients: #{client.campaigns.recipient_count(id)[:count]}"

check = client.campaigns.validate(id).data
abort "campaign not ready: #{check[:errors].inspect}" unless check[:valid]

client.campaigns.schedule(id, scheduled_at: Time.now + 2 * 3600, timezone: "Europe/London")
puts "scheduled #{id}"

# Later, once it has sent:
stats = client.campaigns.analytics(id).data
puts format("delivered %d, open rate %.1f%%, click rate %.1f%%",
            stats[:delivered], stats[:openRate], stats[:clickRate])
