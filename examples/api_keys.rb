# frozen_string_literal: true

# Creates a least-privilege key for a service that only sends email, then
# rotates it. Managing keys needs a key with the api_keys.write scope (or admin).
#
#   ruby examples/api_keys.rb <project-id>

require "mailermine"

project_id = ARGV.fetch(0) { abort "usage: api_keys.rb <project-id>" }
client = MailerMine::Client.new

key = client.api_keys.create(project_id, name: "checkout-service", scopes: MailerMine::ScopePresets::SENDING_ONLY).data
# The plaintext secret is returned only on create and rotate: store it now.
puts "created key #{key[:id]} (#{key[:masked_key]})"

rotated = client.api_keys.rotate(project_id, key[:id]).data
puts "rotated key #{rotated[:id]}"
