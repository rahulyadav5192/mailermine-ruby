# frozen_string_literal: true

# Sends a transactional email with HTML, a text part, tags, metadata and an
# attachment, then reads its delivery status back.
#
#   MAILERMINE_API_KEY=... ruby examples/send_email.rb you@example.com

require "mailermine"

recipient = ARGV.fetch(0) { abort "usage: send_email.rb <recipient>" }
client = MailerMine::Client.new # reads MAILERMINE_API_KEY

receipt = "Order 1042\nTotal: $49.00\n"
response = client.emails.send(
  {
    from: "Acme <hello@acme.com>",
    to: recipient,
    reply_to: "support@acme.com",
    subject: "Your receipt for order 1042",
    html: "<h1>Thanks for your order</h1><p>Your receipt is attached.</p>",
    text: "Thanks for your order. Your receipt is attached.",
    tags: ["receipt"],
    metadata: { order_id: 1042 },
    attachments: [
      # pack("m0") is strict Base64 (Base64.strict_encode64 needs the base64 gem on Ruby 3.4+).
      { filename: "receipt.txt", content: [receipt].pack("m0"), content_type: "text/plain" }
    ]
  },
  # Safe to retry from your own code too: the same key never sends twice.
  idempotency_key: "order-1042-receipt"
)
puts "queued #{response.data[:uuid]} (status #{response.data[:status]})"

# Delivery status arrives asynchronously; read it back from the delivery log.
puts "current status: #{client.emails.get(response.data[:uuid])[:status]}"
