# frozen_string_literal: true

# Adds a sending domain, prints the DNS records to publish, and checks
# verification.
#
#   ruby examples/domains.rb mail.acme.com

require "mailermine"

name = ARGV.fetch(0) { abort "usage: domains.rb <domain>" }
client = MailerMine::Client.new

domain = client.domains.create(domain: name)

puts "Publish these records at your DNS provider:"
client.domains.dns_records(domain.data[:id]).data.each do |record|
  puts format("  %-5s %-45s %s", record[:record_type], record[:record_name], record[:record_value])
end

# Run this again once DNS has propagated (minutes to a few hours).
verified = client.domains.verify(domain.data[:id]).data
puts "verified=#{verified[:verified]} dkim=#{verified[:dkim_status]} spf=#{verified[:spf_status]}"
