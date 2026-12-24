# frozen_string_literal: true

module MailerMine
  module Resources
    # Transactional email.
    class Emails < Base
      # Queue a transactional email for delivery.
      #
      #   client.emails.send(from: "hi@acme.com", to: "user@example.com", subject: "Hi", html: "<p>Hi</p>")
      #
      # Pass idempotency_key: to make retries from your own code safe; without
      # one the SDK adds a random key that it reuses across its own retries.
      # @return [MailerMine::Response] data is the queued message
      def send(params = nil, idempotency_key: nil, **attributes)
        unless idempotency_key.nil? || (idempotency_key.is_a?(String) && !idempotency_key.empty? && idempotency_key.length <= 255)
          raise ArgumentError, "idempotency_key must be a non-empty string of at most 255 characters"
        end

        body = merge_params(params, attributes)
        to = body[:to] || body["to"]
        body = body.merge(to: [to]).reject { |k, _| k == "to" } if to.is_a?(String)
        call(:send_email, body: body, idempotency_key: idempotency_key)
      end

      # List recently sent and queued messages.
      def list(params = nil, **query)
        call_list(:list_messages, query: merge_params(params, query))
      end

      # Retrieve one message.
      def get(message_id)
        call(:get_message, path: [message_id])
      end

      # List the lifecycle events of one message.
      def events(message_id)
        call_list(:message_events, path: [message_id])
      end
    end

    # Workspace projects.
    class Projects < Base
      def create(params = nil, **attributes)
        call(:create_project, body: merge_params(params, attributes))
      end

      def list(params = nil, **query)
        call_list(:list_projects, query: merge_params(params, query))
      end

      def get(project_id)
        call(:get_project, path: [project_id])
      end

      def update(project_id, params = nil, **attributes)
        call(:update_project, path: [project_id], body: merge_params(params, attributes))
      end

      def delete(project_id)
        call_delete(:delete_project, path: [project_id])
      end
    end

    # A project's API keys.
    class ApiKeys < Base
      # Create a key. The plain-text key is returned only once.
      def create(project_id, params = nil, **attributes)
        call(:create_api_key, path: [project_id], body: merge_params(params, attributes))
      end

      def list(project_id, params = nil, **query)
        call_list(:list_api_keys, path: [project_id], query: merge_params(params, query))
      end

      def get(project_id, api_key_id)
        call(:get_api_key, path: [project_id, api_key_id])
      end

      def update(project_id, api_key_id, params = nil, **attributes)
        call(:update_api_key, path: [project_id, api_key_id], body: merge_params(params, attributes))
      end

      def delete(project_id, api_key_id)
        call_delete(:delete_api_key, path: [project_id, api_key_id])
      end

      # Issue a new secret. The new key is returned only once.
      def rotate(project_id, api_key_id)
        call(:rotate_api_key, path: [project_id, api_key_id])
      end

      def reveal(project_id, api_key_id)
        call(:reveal_api_key, path: [project_id, api_key_id])
      end
    end

    # Sending domains.
    class Domains < Base
      STATUS_KEYS = %i[
        status verified verification_status dns_status dkim_status spf_status
        tracking_status last_checked_at verification_error
      ].freeze

      def create(params = nil, **attributes)
        call(:create_domain, body: merge_params(params, attributes))
      end

      def list(params = nil, **query)
        call_list(:list_domains, query: merge_params(params, query))
      end

      def get(domain_id)
        call(:get_domain, path: [domain_id])
      end

      # Re-check the domain's DNS records.
      def verify(domain_id)
        call(:verify_domain, path: [domain_id])
      end

      # The DNS records to publish.
      # @return [MailerMine::Response] data is an Array of records
      def dns_records(domain_id)
        domain = get(domain_id)
        domain.with_data((domain.data || {})[:dns_records] || [])
      end

      # Verification summary.
      def status(domain_id)
        domain = get(domain_id)
        data = domain.data || {}
        domain.with_data(STATUS_KEYS.each_with_object({}) { |k, out| out[k] = data[k] })
      end

      def delete(domain_id)
        call_delete(:delete_domain, path: [domain_id])
      end
    end

    # Email templates.
    class Templates < Base
      def create(params = nil, **attributes)
        call(:create_template, body: merge_params(params, attributes))
      end

      def list(params = nil, **query)
        call_list(:list_templates, query: merge_params(params, query))
      end

      def get(template_id)
        call(:get_template, path: [template_id])
      end

      def update(template_id, params = nil, **attributes)
        call(:update_template, path: [template_id], body: merge_params(params, attributes))
      end

      # Render with sample variables.
      def preview(template_id, params = nil, **attributes)
        call(:preview_template, path: [template_id], body: merge_params(params, attributes))
      end

      def duplicate(template_id, params = nil, **attributes)
        call(:duplicate_template, path: [template_id], body: merge_params(params, attributes))
      end

      # Send a test render. :to (or :email) is required.
      def test(template_id, params = nil, **attributes)
        body = merge_params(params, attributes)
        to = body[:to] || body["to"] || body[:email] || body["email"]
        raise ArgumentError, "The to field is required." if to.nil? || to.to_s.empty?

        call(:test_template, path: [template_id], body: body.merge(to: to))
      end

      def delete(template_id)
        call_delete(:delete_template, path: [template_id])
      end
    end
  end
end
