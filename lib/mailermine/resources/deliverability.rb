# frozen_string_literal: true

module MailerMine
  module Resources
    # Account-wide delivery and engagement analytics.
    #
    # Every method takes optional filters: from:, to: (ISO-8601 strings or
    # Time), and campaign: to switch the metric methods to one campaign.
    class Analytics < Base
      # Headline metrics; a campaign's analytics with campaign:.
      def overview(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        id = campaign_id(filters)
        return client.campaigns.analytics(id) if id

        request(:analytics_overview, filters)
      end

      def deliveries(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        id = campaign_id(filters)
        return client.campaigns.deliveries(id) if id

        message_slice(filters, :sent, :delivered)
      end

      def opens(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        id = campaign_id(filters)
        return client.campaigns.opens(id) if id

        engagement_slice(filters, :opens, :unique_opens, :open_rate, :sent, :delivered)
      end

      def clicks(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        id = campaign_id(filters)
        return client.campaigns.clicks(id) if id

        engagement_slice(filters, :clicks, :unique_clicks, :ctr, :ctor, :sent, :delivered)
      end

      def bounces(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        id = campaign_id(filters)
        return client.campaigns.bounces(id) if id

        message_slice(filters, :bounced, :sent, :delivered)
      end

      def complaints(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        id = campaign_id(filters)
        return client.campaigns.complaints(id) if id

        message_slice(filters, :complained, :sent, :delivered)
      end

      # { count:, events: } from email.unsubscribed events.
      def unsubscribes(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        id = campaign_id(filters)
        return client.campaigns.unsubscribes(id) if id

        events = call_list(:list_events, query: {
                             event_type: "email.unsubscribed", from: filters[:from], to: filters[:to],
                             per_page: filters[:per_page] || 100
                           })
        Response.new(data: { count: events.size, events: events.data }, message: "OK",
                     rate_limit: events.rate_limit, raw: events.raw)
      end

      # Sending totals; a campaign's delivery metrics with campaign:.
      def usage(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        id = campaign_id(filters)
        return client.campaigns.delivery(id) if id

        message_slice(filters, :sent, :delivered, :opened, :clicked, :bounced, :complained)
      end

      # Recent activity from the overview.
      def activity(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        response = overview(**filters)
        data = response.data.is_a?(Hash) ? response.data : {}
        items = data[:recentActivity] || data[:recent_activity]
        items = items.is_a?(Array) ? items : []
        Collection.new(
          data: items, pagination: Pagination.new(current_page: 1, per_page: items.size, total: items.size, last_page: 1),
          message: response.message, success: response.success?, rate_limit: response.rate_limit, raw: response.raw
        )
      end

      def messages(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        request(:analytics_messages, filters)
      end

      def engagement(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        request(:analytics_engagement, filters)
      end

      def campaigns(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        request(:analytics_campaigns, filters)
      end

      def domains(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        request(:analytics_domains, filters)
      end

      def projects(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        request(:analytics_projects, filters)
      end

      def providers(params = nil, **filters)
        filters = Util.symbolize(merge_params(params, filters))
        request(:analytics_providers, filters)
      end

      private

      def campaign_id(filters)
        id = filters[:campaign] || filters[:campaign_id]
        id.nil? || id.to_s.empty? ? nil : id.to_s
      end

      def request(operation, filters)
        call(operation, query: { from: filters[:from], to: filters[:to] })
      end

      def message_slice(filters, *keys)
        response = messages(**filters)
        data = response.data.is_a?(Hash) ? response.data : {}
        totals = data[:totals].is_a?(Hash) ? data[:totals] : data
        response.with_data(Util.pick(totals, *keys))
      end

      def engagement_slice(filters, *keys)
        response = engagement(**filters)
        response.with_data(Util.pick(response.data, *keys))
      end
    end

    # Message and delivery lifecycle events.
    class Events < Base
      # Accepts campaign_id:/message_id: as aliases of campaign:/message:.
      def list(params = nil, **query)
        q = Util.symbolize(merge_params(params, query))
        q[:campaign] ||= q.delete(:campaign_id)
        q[:message] ||= q.delete(:message_id)
        q.delete(:campaign_id)
        q.delete(:message_id)
        call_list(:list_events, query: q)
      end

      def get(event_id)
        call(:get_event, path: [event_id])
      end

      # Events of one message.
      def timeline(message_id)
        call_list(:message_events, path: [message_id])
      end

      def history(message_id)
        timeline(message_id)
      end

      # The message itself.
      def message(message_id)
        call(:get_message, path: [message_id])
      end
    end

    # Delivery logs.
    class Messages < Base
      def list(params = nil, **query)
        call_list(:list_messages, query: merge_params(params, query))
      end

      def get(message_id)
        call(:get_message, path: [message_id])
      end

      def search(query, params = nil, **options)
        list(merge_params(params, options).merge(search: query))
      end

      def filter(params = nil, **query)
        list(merge_params(params, query))
      end

      def events(message_id)
        call_list(:message_events, path: [message_id])
      end

      def timeline(message_id)
        events(message_id)
      end
    end

    # Webhook endpoints and deliveries, plus signature verification.
    class Webhooks < Base
      DEFAULT_TOLERANCE_SECONDS = 300

      # Create a webhook. Its signing secret is returned only once.
      def create(params = nil, **attributes)
        call(:create_webhook, body: merge_params(params, attributes))
      end

      def list(params = nil, **query)
        call_list(:list_webhooks, query: merge_params(params, query))
      end

      def get(webhook_id)
        call(:get_webhook, path: [webhook_id])
      end

      def update(webhook_id, params = nil, **attributes)
        call(:update_webhook, path: [webhook_id], body: optional_body(merge_params(params, attributes)))
      end

      def delete(webhook_id)
        call_delete(:delete_webhook, path: [webhook_id])
      end

      # Queue a test delivery. Optional event_type:.
      def test(webhook_id, params = nil, **attributes)
        call(:test_webhook, path: [webhook_id], body: optional_body(merge_params(params, attributes)))
      end

      # Rotate the signing secret. The new secret is returned only once.
      def rotate_secret(webhook_id)
        call(:rotate_webhook_secret, path: [webhook_id])
      end

      def enable(webhook_id)
        call(:enable_webhook, path: [webhook_id])
      end

      def disable(webhook_id)
        call(:disable_webhook, path: [webhook_id])
      end

      def deliveries(webhook_id, params = nil, **query)
        call_list(:list_webhook_deliveries, path: [webhook_id], query: merge_params(params, query))
      end

      def delivery(delivery_id)
        call(:get_webhook_delivery, path: [delivery_id])
      end

      def logs(webhook_id, params = nil, **query)
        deliveries(webhook_id, params, **query)
      end

      def failures(webhook_id, params = nil, **query)
        deliveries(webhook_id, merge_params(params, query).merge(status: "failed"))
      end

      # Replay deliveries in bulk (failed_only:, from:, to:, event_types:, delivery_ids:).
      def replay(webhook_id, params = nil, **attributes)
        call(:replay_webhook_deliveries, path: [webhook_id], body: optional_body(merge_params(params, attributes)))
      end

      # Retry one delivery.
      def retry(delivery_id)
        call(:replay_webhook_delivery, path: [delivery_id])
      end

      # Same as MailerMine::Webhooks.verify.
      def verify(payload, signature, secret, timestamp = nil, tolerance = DEFAULT_TOLERANCE_SECONDS)
        self.class.verify(payload, signature, secret, timestamp, tolerance)
      end

      # Same as MailerMine::Webhooks.verify_headers.
      def verify_headers(payload, headers, secret, tolerance = DEFAULT_TOLERANCE_SECONDS)
        self.class.verify_headers(payload, headers, secret, tolerance)
      end

      # Verify a webhook signature.
      #
      # MailerMine signs "{timestamp}.{raw_body}" with HMAC-SHA256 and sends the
      # timestamp in X-MailerMine-Timestamp and the signature in
      # X-MailerMine-Signature ("sha256=<hex>"). Pass the timestamp so the
      # signature matches and stale deliveries are rejected. Without a timestamp
      # only a body-only signature is checked (legacy). A tolerance of 0
      # disables the age check. Prefer verify_headers.
      def self.verify(payload, signature, secret, timestamp = nil, tolerance = DEFAULT_TOLERANCE_SECONDS)
        return false if secret.nil? || secret.to_s.empty? || signature.nil? || signature.to_s.strip.empty?

        normalized = signature.to_s.strip
        normalized = normalized[7..-1] if normalized.downcase.start_with?("sha256=")
        return false unless normalized =~ /\A[a-f0-9]{64}\z/i

        signed = payload.to_s
        unless timestamp.nil? || timestamp.to_s.empty?
          seconds = Integer(timestamp.to_s.strip, 10) rescue nil
          return false if seconds.nil?
          return false if tolerance.to_f.positive? && (Time.now.to_i - seconds).abs > tolerance.to_f

          signed = "#{seconds}.#{payload}"
        end

        expected = OpenSSL::HMAC.hexdigest("SHA256", secret.to_s, signed)
        secure_compare(expected, normalized.downcase)
      end

      # Verify from request headers (X-MailerMine-Signature and
      # X-MailerMine-Timestamp, falling back to legacy X-Relay-*). Accepts a
      # Hash with any header-name casing, Rack-style HTTP_* keys, or a Rails
      # request.headers object.
      #
      #   MailerMine::Webhooks.verify_headers(request.raw_post, request.headers, ENV["MAILERMINE_WEBHOOK_SECRET"])
      def self.verify_headers(payload, headers, secret, tolerance = DEFAULT_TOLERANCE_SECONDS)
        signature = header(headers, "X-MailerMine-Signature") || header(headers, "X-Relay-Signature")
        timestamp = header(headers, "X-MailerMine-Timestamp") || header(headers, "X-Relay-Timestamp")
        return false if signature.nil? || timestamp.nil?

        verify(payload, signature, secret, timestamp, tolerance)
      end

      def self.header(headers, name)
        rack = "HTTP_#{name.upcase.tr('-', '_')}"
        if headers.respond_to?(:each_pair) || headers.is_a?(Hash)
          pairs = headers.respond_to?(:each_pair) ? headers.each_pair : headers.each
          pairs.each do |key, value|
            next unless key.to_s.casecmp(name).zero? || key.to_s == rack

            value = value.first if value.is_a?(Array)
            return value.to_s unless value.nil? || value.to_s.empty?
          end
        end
        if headers.respond_to?(:[])
          [name, rack].each do |key|
            value = headers[key] rescue nil
            value = value.first if value.is_a?(Array)
            return value.to_s unless value.nil? || value.to_s.empty?
          end
        end
        nil
      end

      def self.secure_compare(a, b)
        return false unless a.bytesize == b.bytesize

        result = 0
        a.bytes.zip(b.bytes) { |x, y| result |= x ^ y }
        result.zero?
      end
      private_class_method :header, :secure_compare
    end

    # The account suppression list.
    class Suppressions < Base
      EMAIL_PATTERN = /\A[^\s@]+@[^\s@]+\.[^\s@]+\z/.freeze

      def list(params = nil, **query)
        call_list(:list_suppressions, query: merge_params(params, query))
      end

      def get(suppression_id)
        call(:get_suppression, path: [suppression_id])
      end

      def add(params = nil, **attributes)
        call(:create_suppression, body: merge_params(params, attributes))
      end

      def remove(suppression_id)
        call_delete(:delete_suppression, path: [suppression_id])
      end

      def restore(suppression_id)
        call(:restore_suppression, path: [suppression_id])
      end

      # Whether an address is suppressed: { email:, suppressed:, suppression: }.
      def check(email)
        normalized = email.to_s.strip.downcase
        raise ArgumentError, "A valid email address is required." unless normalized =~ EMAIL_PATTERN

        matches = list(search: normalized, per_page: 100)
        suppression = matches.find { |item| item[:email].to_s.downcase == normalized }
        Response.new(data: { email: normalized, suppressed: !suppression.nil?, suppression: suppression },
                     message: "OK", rate_limit: matches.rate_limit, raw: matches.raw)
      end
    end
  end

  # Webhook signature helpers: MailerMine::Webhooks.verify / .verify_headers.
  Webhooks = Resources::Webhooks
end
