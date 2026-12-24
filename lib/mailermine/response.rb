# frozen_string_literal: true

module MailerMine
  # Rate-limit state from X-RateLimit-* headers.
  class RateLimit
    # @return [Integer] requests allowed per window
    attr_reader :limit
    # @return [Integer] requests left in the current window
    attr_reader :remaining
    # @return [Time, nil] when the window resets
    attr_reader :resets_at

    def initialize(limit:, remaining:, resets_at: nil)
      @limit = limit
      @remaining = remaining
      @resets_at = resets_at
    end

    # Seconds until the window resets (0 when unknown or past).
    def seconds_until_reset
      return 0 if resets_at.nil?

      [(resets_at - Time.now).ceil, 0].max
    end

    # @param headers [Hash{String => String}] lower-cased header names
    def self.from_headers(headers)
      limit = number(headers["x-ratelimit-limit"])
      remaining = number(headers["x-ratelimit-remaining"])
      return nil if limit.nil? || remaining.nil?

      reset = number(headers["x-ratelimit-reset"])
      new(limit: limit.to_i, remaining: remaining.to_i, resets_at: reset && Time.at(reset.to_i))
    end

    def self.number(value)
      Float(value.to_s.strip)
    rescue ArgumentError
      nil
    end
    private_class_method :number
  end

  # A successful single-object response.
  class Response
    # @return [Object] the decoded "data" member (Hashes have symbol keys)
    attr_reader :data
    # @return [String] the API's message
    attr_reader :message
    # @return [MailerMine::RateLimit, nil]
    attr_reader :rate_limit
    # @return [String, nil] the undecoded response body
    attr_reader :raw

    def initialize(data:, message: "", success: true, rate_limit: nil, raw: nil)
      @data = data
      @message = message
      @success = success
      @rate_limit = rate_limit
      @raw = raw
    end

    def success?
      @success
    end
    alias success success?

    # Shorthand for data[key] when data is a Hash.
    def [](key)
      data.is_a?(Hash) ? data[key.to_sym] : nil
    end

    def to_h
      { data: data, message: message, success: success? }
    end

    def with_data(new_data)
      Response.new(data: new_data, message: message, success: success?, rate_limit: rate_limit, raw: raw)
    end
  end

  # Pagination metadata of list responses.
  class Pagination
    attr_reader :current_page, :per_page, :total, :last_page

    def initialize(current_page:, per_page:, total:, last_page:)
      @current_page = current_page
      @per_page = per_page
      @total = total
      @last_page = last_page
    end

    def next_page?
      current_page < last_page
    end

    def previous_page?
      current_page > 1
    end

    def self.from_meta(meta, count)
      meta = {} unless meta.is_a?(Hash)
      read = lambda do |key, fallback|
        value = meta[key]
        value.is_a?(Numeric) ? value.to_i : fallback
      end
      new(
        current_page: read.call(:current_page, 1),
        per_page: read.call(:per_page, count),
        total: read.call(:total, count),
        last_page: read.call(:last_page, 1)
      )
    end
  end

  # A successful list response. Enumerable over its items.
  class Collection < Response
    include Enumerable

    # @return [MailerMine::Pagination]
    attr_reader :pagination

    def initialize(data:, pagination:, **options)
      super(data: data, **options)
      @pagination = pagination
    end

    alias items data

    def each(&block)
      data.each(&block)
    end

    def size
      data.size
    end
    alias length size

    def [](index)
      data[index]
    end
  end
end
