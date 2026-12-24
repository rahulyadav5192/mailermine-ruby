# frozen_string_literal: true

module MailerMine
  # The MailerMine API client. Thread-safe; create one and share it.
  #
  #   client = MailerMine::Client.new(api_key: ENV.fetch("MAILERMINE_API_KEY"))
  #   client.emails.send(
  #     from: "Acme <hello@acme.com>",
  #     to: ["user@example.com"],
  #     subject: "Welcome",
  #     html: "<p>Hello</p>",
  #     text: "Hello"
  #   )
  class Client
    DEFAULT_BASE_URL = "https://mailermine.com/api/v1"
    DEFAULT_TIMEOUT = 30
    DEFAULT_MAX_RETRIES = 2
    DEFAULT_MAX_RETRY_DELAY = 30
    DEFAULT_USER_AGENT = "mailermine-ruby/#{VERSION}"

    RESOURCES = {
      emails: "Emails", projects: "Projects", api_keys: "ApiKeys", domains: "Domains",
      templates: "Templates", contacts: "Contacts", lists: "Lists", segments: "Segments",
      tags: "Tags", audiences: "Audiences", campaigns: "Campaigns", imports: "Imports",
      exports: "Exports", analytics: "Analytics", events: "Events", messages: "Messages",
      webhooks: "Webhooks", suppressions: "Suppressions"
    }.freeze

    attr_reader :api_key, :base_url, :timeout, :user_agent, :max_retries, :max_retry_delay

    # @param api_key [String] required; falls back to ENV["MAILERMINE_API_KEY"]
    # @param base_url [String] API base URL (trailing slashes removed); falls back to
    #   ENV["MAILERMINE_BASE_URL"], then https://mailermine.com/api/v1
    # @param timeout [Numeric] per-attempt timeout in seconds (default 30)
    # @param max_retries [Integer] retries for 429/502/503/504 and network errors (default 2)
    # @param max_retry_delay [Numeric] longest single wait between retries, in seconds (default 30)
    # @param user_agent [String]
    def initialize(api_key = nil, base_url: nil, timeout: DEFAULT_TIMEOUT,
                   max_retries: DEFAULT_MAX_RETRIES, max_retry_delay: DEFAULT_MAX_RETRY_DELAY,
                   user_agent: DEFAULT_USER_AGENT, **options)
      api_key = options.fetch(:api_key, api_key) || ENV["MAILERMINE_API_KEY"]
      if api_key.to_s.strip.empty?
        raise ArgumentError, "MailerMine requires a non-empty api_key (or the MAILERMINE_API_KEY environment variable)"
      end

      base_url ||= ENV["MAILERMINE_BASE_URL"].to_s.strip.empty? ? DEFAULT_BASE_URL : ENV["MAILERMINE_BASE_URL"]
      @api_key = api_key.to_s.strip
      @base_url = normalize_base_url(base_url)
      @timeout = positive_number(timeout, "timeout")
      @max_retries = non_negative_integer(max_retries, "max_retries")
      @max_retry_delay = non_negative_number(max_retry_delay, "max_retry_delay")
      raise ArgumentError, "MailerMine user_agent must be a non-empty string" if user_agent.to_s.strip.empty?

      @user_agent = user_agent.to_s.strip
      @transport = Transport.new(self)
      @resources = {}
      @resource_lock = Mutex.new
    end

    # Rate-limit state from the most recent response that carried
    # X-RateLimit-* headers, or nil.
    # @return [MailerMine::RateLimit, nil]
    def rate_limit
      @transport.last_rate_limit
    end

    RESOURCES.each do |name, class_name|
      define_method(name) do
        @resources[name] || @resource_lock.synchronize do
          @resources[name] ||= Resources.const_get(class_name).new(self)
        end
      end
    end

    # @api private
    def request(operation, **options)
      @transport.request(operation, **options)
    end

    def inspect
      "#<MailerMine::Client base_url=#{base_url.inspect}>"
    end

    private

    def normalize_base_url(value)
      trimmed = value.to_s.strip.sub(%r{/+\z}, "")
      uri = URI.parse(trimmed)
      raise URI::InvalidURIError unless uri.is_a?(URI::HTTP) && uri.host

      trimmed
    rescue URI::InvalidURIError
      raise ArgumentError, "MailerMine base_url is not a valid URL: #{value.inspect}"
    end

    def positive_number(value, name)
      raise ArgumentError, "MailerMine #{name} must be a positive number" unless value.is_a?(Numeric) && value.positive?

      value
    end

    def non_negative_number(value, name)
      raise ArgumentError, "MailerMine #{name} must be zero or more" unless value.is_a?(Numeric) && value >= 0

      value
    end

    def non_negative_integer(value, name)
      raise ArgumentError, "MailerMine #{name} must be a non-negative integer" unless value.is_a?(Integer) && value >= 0

      value
    end
  end
end
