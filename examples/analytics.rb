# frozen_string_literal: true

# Prints the last 30 days of sending and engagement.

require "date"
require "mailermine"

client = MailerMine::Client.new
range = { from: (Date.today - 30).iso8601, to: Date.today.iso8601 }

totals = client.analytics.messages(range).data[:totals]
puts "sent #{totals[:sent]}, delivered #{totals[:delivered]}, opened #{totals[:opened]}, " \
     "clicked #{totals[:clicked]}, bounced #{totals[:bounced]}, complaints #{totals[:complained]}"

client.analytics.providers(range).data[:providers].each { |provider| p provider }

# Narrow any slice to one campaign:
#   client.analytics.opens(campaign: campaign_id)
