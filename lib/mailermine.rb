# frozen_string_literal: true

require "json"
require "net/http"
require "openssl"
require "securerandom"
require "time"
require "timeout"
require "uri"

require_relative "mailermine/version"
require_relative "mailermine/errors"
require_relative "mailermine/response"
require_relative "mailermine/generated/operations"
require_relative "mailermine/transport"
require_relative "mailermine/scopes"
require_relative "mailermine/resources/base"
require_relative "mailermine/resources/core"
require_relative "mailermine/resources/marketing"
require_relative "mailermine/resources/campaigns"
require_relative "mailermine/resources/deliverability"
require_relative "mailermine/client"
require_relative "mailermine/mailer"
require_relative "mailermine/railtie" if defined?(::Rails::Railtie)

# Official Ruby SDK for the MailerMine email API.
#
#   client = MailerMine::Client.new(api_key: ENV.fetch("MAILERMINE_API_KEY"))
#   client.emails.send(from: "hello@acme.com", to: "user@example.com", subject: "Hi", text: "Hi")
#
# Or configure once and use the shared client:
#
#   MailerMine.api_key = ENV.fetch("MAILERMINE_API_KEY")
#   MailerMine.client.emails.send(...)
module MailerMine
  class << self
    # Default API key for MailerMine.client and the ActionMailer delivery method.
    attr_reader :api_key

    def api_key=(value)
      @api_key = value
      @client = nil
    end

    # Extra Client options (base_url:, timeout:, max_retries:, ...) for MailerMine.client.
    def client_options=(options)
      @client_options = options
      @client = nil
    end

    def client_options
      @client_options ||= {}
    end

    #   MailerMine.configure do |config|
    #     config.api_key = ENV["MAILERMINE_API_KEY"]
    #     config.client_options = { max_retries: 3 }
    #   end
    def configure
      yield self
      @client = nil
      self
    end

    # A client built from MailerMine.api_key (memoized until reconfigured).
    def client
      @client ||= Client.new(api_key: api_key, **client_options)
    end
  end
end
