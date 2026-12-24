# frozen_string_literal: true

module MailerMine
  # Base class for every error this SDK raises on purpose.
  class Error < StandardError; end

  # Raised for every failed API call. Specific failures raise a subclass:
  #
  #   401 → AuthenticationError
  #   403 → MissingScopeError (when errors.scope is present) or PlanError
  #   404 → NotFoundError
  #   422 → ValidationError
  #   429 → RateLimitError
  #
  # Network failures raise ApiError with status 0.
  class ApiError < Error
    # @return [Integer] HTTP status, or 0 for transport and client-side errors
    attr_reader :status
    # @return [Hash, String, nil] decoded error body (symbol keys) or raw text
    attr_reader :body
    # @return [MailerMine::RateLimit, nil] rate-limit state from the error response
    attr_accessor :rate_limit

    def initialize(message = "MailerMine API request failed", status: 0, body: nil, rate_limit: nil)
      super(message)
      @status = status
      @body = body
      @rate_limit = rate_limit
    end

    # Whether retrying the same request later may succeed (429 and 5xx).
    def retryable?
      status == 429 || status >= 500
    end
    alias is_retryable retryable?
  end

  # The API key is missing, invalid, expired or revoked.
  class AuthenticationError < ApiError; end

  # The account plan or API key does not permit the operation.
  class PlanError < ApiError; end

  # The API key is valid but lacks a scope this endpoint requires (403 with
  # errors.scope). Subclass of PlanError, so `rescue PlanError` still matches.
  class MissingScopeError < PlanError
    # @return [Array<String>] scopes the key would need, e.g. ["domains.read"]
    attr_reader :missing_scopes

    def initialize(message = "Missing scope", missing_scopes: [], **options)
      super(message, **options)
      @missing_scopes = missing_scopes
    end
  end

  # The requested object does not exist.
  class NotFoundError < ApiError; end

  # The request failed validation (422).
  class ValidationError < ApiError
    # @return [Hash{String => Array<String>}] messages per invalid field
    attr_reader :errors

    def initialize(message = "The given data was invalid.", errors: {}, **options)
      super(message, **options)
      @errors = errors
    end
  end

  # The API rate limit was exceeded (429).
  class RateLimitError < ApiError
    # @return [Integer, nil] the Retry-After header in seconds
    attr_reader :retry_after

    def initialize(message = "Too many requests", retry_after: nil, **options)
      super(message, **options)
      @retry_after = retry_after
    end
  end

  # Turns an error response into the matching exception.
  module ErrorMapper
    module_function

    def from_response(status, body_text, headers, rate_limit)
      decoded = parse(body_text)
      record = decoded.is_a?(Hash) ? decoded : {}
      message = [record[:message], record[:error]].find { |v| v.is_a?(String) && !v.empty? }
      message ||= REASONS.fetch(status, "MailerMine API request failed")
      options = { status: status, body: decoded, rate_limit: rate_limit }

      case status
      when 401 then AuthenticationError.new(message, **options)
      when 403
        scopes = missing_scopes(record[:errors])
        if scopes.empty?
          PlanError.new(message, **options)
        else
          MissingScopeError.new(message, missing_scopes: scopes, **options)
        end
      when 404 then NotFoundError.new(message, **options)
      when 422 then ValidationError.new(message, errors: validation_errors(record[:errors]), **options)
      when 429
        retry_after = Integer(headers["retry-after"].to_s.strip, 10) rescue nil
        RateLimitError.new(message, retry_after: retry_after, **options)
      else ApiError.new(message, **options)
      end
    end

    def parse(text)
      return nil if text.nil? || text.strip.empty?

      JSON.parse(text, symbolize_names: true)
    rescue JSON::ParserError
      text.strip
    end

    def missing_scopes(errors)
      return [] unless errors.is_a?(Hash)

      Array(errors[:scope]).select { |s| s.is_a?(String) && !s.empty? }
    end

    def validation_errors(errors)
      return {} unless errors.is_a?(Hash)

      errors.each_with_object({}) do |(field, messages), out|
        out[field.to_s] = messages.is_a?(Array) ? messages.select { |m| m.is_a?(String) } : [messages.to_s]
      end
    end

    REASONS = {
      400 => "Bad Request", 401 => "Unauthorized", 403 => "Forbidden", 404 => "Not Found",
      405 => "Method Not Allowed", 409 => "Conflict", 422 => "Unprocessable Entity",
      429 => "Too Many Requests", 500 => "Internal Server Error", 502 => "Bad Gateway",
      503 => "Service Unavailable", 504 => "Gateway Timeout"
    }.freeze
  end
end
