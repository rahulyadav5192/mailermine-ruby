# frozen_string_literal: true

# Manages an audience: upserts a contact, adds it to a list, tags it,
# previews a segment and pages through contacts.

require "mailermine"

client = MailerMine::Client.new

# Upsert: updates the contact with this email if it exists, creates it otherwise.
contact = client.contacts.upsert(
  email: "ada@example.com",
  first_name: "Ada",
  tag_names: ["beta"],
  metadata: { plan: "pro" }
).data

list = client.lists.create(name: "Newsletter").data
client.lists.add_contact(list[:id], contact[:id])

tag = client.tags.create(name: "vip").data
client.tags.assign(contact_ids: contact[:id], tag_ids: tag[:id])

# Preview who an unsaved rule set matches before creating the segment.
preview = client.segments.preview(nil, logic: "and", rules: [{ field: "status", operator: "equals", value: "active" }])
puts "active contacts: #{preview.data[:count]}"

# Page through every subscribed contact.
page = 1
loop do
  contacts = client.contacts.list(subscribed: true, per_page: 100, page: page)
  contacts.each { |c| puts c[:email] }
  break unless contacts.pagination.next_page?

  page += 1
end
