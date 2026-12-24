# frozen_string_literal: true

module MailerMine
  module Resources
    # Shared request helpers for resources.
    # @api private
    class Base
      def initialize(client)
        @client = client
      end

      def inspect
        "#<#{self.class.name}>"
      end

      private

      attr_reader :client

      def call(operation, path: [], query: nil, body: nil, file: nil, idempotency_key: nil)
        result = client.request(operation, path: Array(path), query: query, body: body, file: file,
                                           idempotency_key: idempotency_key)
        envelope = parse(result.body)
        Response.new(
          data: envelope[:data], message: envelope[:message].to_s, success: envelope[:success] != false,
          rate_limit: result.rate_limit, raw: result.body
        )
      end

      def call_list(operation, path: [], query: nil)
        result = client.request(operation, path: Array(path), query: query)
        envelope = parse(result.body)
        items = envelope[:data].is_a?(Array) ? envelope[:data] : []
        Collection.new(
          data: items, pagination: Pagination.from_meta(envelope[:meta], items.size),
          message: envelope[:message].to_s, success: envelope[:success] != false,
          rate_limit: result.rate_limit, raw: result.body
        )
      end

      def call_delete(operation, path:)
        call(operation, path: path).with_data(deleted: true)
      end

      def call_text(operation, path:)
        result = client.request(operation, path: Array(path))
        Response.new(data: result.body, message: "", rate_limit: result.rate_limit, raw: result.body)
      end

      def parse(text)
        return {} if text.nil? || text.strip.empty?

        parsed = JSON.parse(text, symbolize_names: true)
        parsed.is_a?(Hash) ? parsed : { data: parsed }
      rescue JSON::ParserError => e
        raise ApiError.new("MailerMine returned a response that is not valid JSON: #{e.message}", status: 0)
      end

      def merge_params(positional, keywords)
        Util.params(positional, keywords)
      end

      # nil for an empty body, so optional bodies are omitted instead of sent as {}.
      def optional_body(hash)
        hash.nil? || hash.empty? ? nil : hash
      end

      def ids!(ids, message = "At least one contact id is required.")
        list = Array(ids).flatten.compact.map(&:to_s)
        raise ArgumentError, message if list.empty?

        list
      end
    end
  end
end
