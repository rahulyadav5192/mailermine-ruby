# frozen_string_literal: true

module MailerMine
  # Sends requests with retries, idempotency keys and rate-limit capture.
  #
  # Retry rules (shared by every MailerMine SDK): 429 is always retried unless
  # Retry-After exceeds max_retry_delay; 502/503/504 and network errors only
  # for GET/HEAD/OPTIONS/PUT/DELETE or requests carrying an Idempotency-Key.
  # Backoff is exponential with jitter.
  #
  # @api private
  class Transport
    IDEMPOTENCY_HEADER = "Idempotency-Key"
    SAFE_METHODS = %i[get head options put delete].freeze
    RETRYABLE_STATUSES = [502, 503, 504].freeze
    NETWORK_ERRORS = [
      IOError, EOFError, SocketError, SystemCallError, Timeout::Error,
      OpenSSL::SSL::SSLError, Net::OpenTimeout, Net::ReadTimeout
    ].freeze

    # An uploaded file part.
    FilePart = Struct.new(:field, :filename, :content, :content_type)

    # A successful HTTP response.
    Result = Struct.new(:status, :headers, :body, :rate_limit)

    def initialize(client)
      @client = client
      @lock = Mutex.new
      @last_rate_limit = nil
    end

    def last_rate_limit
      @lock.synchronize { @last_rate_limit }
    end

    # @param operation [Symbol] key of Generated::OPERATIONS
    # @param path [Array<String>] path parameter values in template order
    # @param query [Hash, nil]
    # @param body [Hash, nil] JSON body
    # @param file [FilePart, nil] multipart upload
    # @param idempotency_key [String, nil]
    # @return [Result]
    def request(operation, path: [], query: nil, body: nil, file: nil, idempotency_key: nil)
      op = Generated::OPERATIONS.fetch(operation)
      method = op[:method]
      uri = build_uri(op, path, query)
      payload, content_type = encode_body(body, file)

      key = idempotency_key
      key ||= SecureRandom.uuid if method == :post && op[:path].sub(%r{/+\z}, "").end_with?("/emails")
      replayable = SAFE_METHODS.include?(method) || !key.nil?

      attempt = 0
      loop do
        begin
          response = perform(method, uri, payload, content_type, key)
        rescue *NETWORK_ERRORS => e
          raise ApiError.new(transport_message(e), status: 0) if !replayable || attempt >= @client.max_retries

          sleep_for(backoff(attempt))
          attempt += 1
          next
        end

        headers = normalize_headers(response)
        rate_limit = RateLimit.from_headers(headers)
        @lock.synchronize { @last_rate_limit = rate_limit } if rate_limit
        status = response.code.to_i

        if attempt < @client.max_retries
          delay = retry_delay(status, headers, attempt, replayable)
          if delay
            sleep_for(delay)
            attempt += 1
            next
          end
        end

        body_text = response.body.to_s.dup.force_encoding(Encoding::UTF_8)
        raise ErrorMapper.from_response(status, body_text, headers, rate_limit) unless status.between?(200, 299)

        return Result.new(status, headers, body_text, rate_limit)
      end
    end

    private

    def build_uri(op, values, query)
      names = op[:path_params]
      index = -1
      path = op[:path].gsub(/\{([^}]+)\}/) do
        index += 1
        value = values[index]
        if value.nil? || value.to_s.strip.empty?
          message = "The #{names[index]} field is required."
          raise ValidationError.new(message, status: 422, errors: { names[index] => [message] })
        end
        escape_segment(value.to_s)
      end
      url = @client.base_url + path
      encoded = encode_query(query)
      url += "?#{encoded}" unless encoded.empty?
      URI.parse(url)
    end

    def escape_segment(value)
      value.gsub(/[^A-Za-z0-9\-._~]/) { |c| c.unpack("C*").map { |b| format("%%%02X", b) }.join }
    end

    def encode_query(query)
      return "" if query.nil? || query.empty?

      pairs = []
      query.each do |key, value|
        next if value.nil? || value == ""

        if value.is_a?(Array)
          value.each { |item| pairs << [key.to_s, item.to_s] }
        else
          pairs << [key.to_s, value.is_a?(Time) ? value.utc.iso8601 : value.to_s]
        end
      end
      URI.encode_www_form(pairs)
    end

    def encode_body(body, file)
      if file
        boundary = "mailermine-#{SecureRandom.hex(16)}"
        filename = file.filename.to_s.gsub(/["\r\n]/, "_")
        data = +""
        data << "--#{boundary}\r\n"
        data << "Content-Disposition: form-data; name=\"#{file.field}\"; filename=\"#{filename}\"\r\n"
        data << "Content-Type: #{file.content_type || 'text/csv'}\r\n\r\n"
        data.force_encoding(Encoding::BINARY)
        data << file.content.to_s.dup.force_encoding(Encoding::BINARY)
        data << "\r\n--#{boundary}--\r\n"
        return [data, "multipart/form-data; boundary=#{boundary}"]
      end
      return [nil, nil] if body.nil?

      [JSON.generate(Util.stringify_keys(body)), "application/json"]
    end

    def perform(method, uri, payload, content_type, key)
      request_class = {
        get: Net::HTTP::Get, post: Net::HTTP::Post, put: Net::HTTP::Put,
        patch: Net::HTTP::Patch, delete: Net::HTTP::Delete
      }.fetch(method)
      req = request_class.new(uri)
      req["Authorization"] = "Bearer #{@client.api_key}"
      req["Accept"] = "application/json"
      req["User-Agent"] = @client.user_agent
      req[IDEMPOTENCY_HEADER] = key if key
      if payload
        req["Content-Type"] = content_type
        req.body = payload
      elsif req.request_body_permitted?
        # Without this, Net::HTTP sends an empty form-encoded body and warns.
        req["Content-Type"] = "application/json"
        req.body = ""
      end

      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = @client.timeout
      http.read_timeout = @client.timeout
      http.write_timeout = @client.timeout if http.respond_to?(:write_timeout=)
      http.start { |conn| conn.request(req) }
    end

    def normalize_headers(response)
      response.each_header.each_with_object({}) { |(k, v), out| out[k.downcase] = v }
    end

    def retry_delay(status, headers, attempt, replayable)
      if status == 429
        retry_after = parse_retry_after(headers["retry-after"])
        return backoff(attempt) if retry_after.nil?

        return retry_after <= @client.max_retry_delay ? retry_after : nil
      end
      return nil unless RETRYABLE_STATUSES.include?(status) && replayable

      delay = parse_retry_after(headers["retry-after"]) || backoff(attempt)
      [delay, @client.max_retry_delay].min
    end

    def parse_retry_after(value)
      return nil if value.nil? || value.strip.empty?

      seconds = Float(value.strip) rescue nil
      return [seconds, 0].max if seconds

      at = Time.httpdate(value.strip) rescue nil
      at && [at - Time.now, 0].max
    end

    def backoff(attempt)
      [(0.5 * (2**attempt)) + (rand(250) / 1000.0), @client.max_retry_delay].min
    end

    def sleep_for(seconds)
      sleep(seconds) if seconds.positive?
    end

    def transport_message(error)
      message = error.message.to_s.strip
      message.empty? ? "Unable to connect to the MailerMine API." : message
    end
  end

  # @api private
  module Util
    module_function

    def stringify_keys(value)
      case value
      when Hash then value.each_with_object({}) { |(k, v), out| out[k.to_s] = stringify_keys(v) }
      when Array then value.map { |v| stringify_keys(v) }
      when Time then value.utc.iso8601
      else value
      end
    end

    def symbolize(value)
      case value
      when Hash then value.each_with_object({}) { |(k, v), out| out[k.to_sym] = symbolize(v) }
      when Array then value.map { |v| symbolize(v) }
      else value
      end
    end

    # Merge a positional params Hash with keyword arguments.
    def params(positional, keywords)
      (positional || {}).to_h.merge(keywords)
    end

    def pick(source, *keys)
      source = {} unless source.is_a?(Hash)
      keys.each_with_object({}) do |key, out|
        camel = key.to_s.gsub(/_([a-z\d])/) { Regexp.last_match(1).upcase }.to_sym
        if source.key?(key)
          out[key] = source[key]
        elsif source.key?(camel)
          out[key] = source[camel]
        end
      end
    end
  end
end
