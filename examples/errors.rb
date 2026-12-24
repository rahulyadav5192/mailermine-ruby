# frozen_string_literal: true

# Shows how to tell API errors apart and read rate limits.

require "mailermine"

client = MailerMine::Client.new(max_retries: 3, timeout: 10)

begin
  client.emails.send(from: "Acme <hello@acme.com>", to: "not-an-email")
  puts "sent"
rescue MailerMine::ValidationError => e
  e.errors.each { |field, messages| puts "#{field}: #{messages.join(', ')}" }
rescue MailerMine::MissingScopeError => e # before PlanError: a missing scope is also a PlanError
  puts "API key lacks scopes: #{e.missing_scopes.join(', ')}"
rescue MailerMine::PlanError => e
  puts "not on your plan: #{e.message}"
rescue MailerMine::RateLimitError => e
  puts "rate limited; retry after #{e.retry_after}s"
rescue MailerMine::AuthenticationError
  puts "check MAILERMINE_API_KEY"
rescue MailerMine::NotFoundError
  puts "not found"
rescue MailerMine::ApiError => e
  puts "status #{e.status}, retryable=#{e.retryable?}: #{e.message}"
end

if (limit = client.rate_limit)
  puts "#{limit.remaining}/#{limit.limit} requests left, resets in #{limit.seconds_until_reset}s"
end
