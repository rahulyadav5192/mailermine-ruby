# frozen_string_literal: true

module MailerMine
  module Resources
    # Marketing campaigns.
    class Campaigns < Base
      STATUS_KEYS = %i[
        uuid status status_label send_immediately scheduled_at timezone
        sent_at started_at completed_at last_processed_at
      ].freeze

      # Create a campaign. Only :name is sent on creation; any other attribute
      # is applied with a follow-up update, as the API requires.
      def create(params = nil, **attributes)
        input = Util.symbolize(merge_params(params, attributes))
        name = input[:name]
        raise ArgumentError, "The name field is required." unless name.is_a?(String) && !name.empty?

        created = call(:create_campaign, body: { name: name })
        configuration = input.reject { |key, _| key == :name }
        return created if configuration.empty?

        id = (created.data || {})[:uuid] || (created.data || {})[:id]
        if id.nil? || id.to_s.empty?
          raise ApiError.new("Campaign was created but the response did not include a UUID.", status: 500, body: created.data)
        end

        update(id, configuration)
      end

      def list(params = nil, **query)
        call_list(:list_campaigns, query: merge_params(params, query))
      end

      def get(campaign_id)
        call(:get_campaign, path: [campaign_id])
      end

      def update(campaign_id, params = nil, **attributes)
        call(:update_campaign, path: [campaign_id], body: merge_params(params, attributes))
      end

      def delete(campaign_id)
        call_delete(:delete_campaign, path: [campaign_id])
      end

      def duplicate(campaign_id, params = nil, **attributes)
        call(:duplicate_campaign, path: [campaign_id], body: optional_body(merge_params(params, attributes)))
      end

      def archive(campaign_id)
        call(:archive_campaign, path: [campaign_id])
      end

      def restore(campaign_id)
        call(:restore_campaign, path: [campaign_id])
      end

      def set_subject(campaign_id, subject)
        update(campaign_id, subject: subject)
      end

      # set_sender(id, "news@acme.com", "Acme") or set_sender(id, from_email: ..., from_name: ...)
      def set_sender(campaign_id, sender = nil, from_name = nil, **options)
        payload = {}
        if sender.is_a?(String)
          payload[:from_email] = sender
          payload[:from_name] = from_name unless from_name.nil?
        else
          options = Util.symbolize(merge_params(sender, options))
          payload[:from_email] = options[:from_email] if options.key?(:from_email)
          payload[:from_name] = options[:from_name] if options.key?(:from_name)
        end
        update(campaign_id, payload)
      end

      # nil clears it.
      def set_reply_to(campaign_id, reply_to)
        update(campaign_id, reply_to: reply_to)
      end

      # nil clears it.
      def set_preheader(campaign_id, preheader)
        update(campaign_id, preview_text: preheader)
      end

      def set_template(campaign_id, template_id)
        update(campaign_id, template_uuid: template_id)
      end

      def recipient_count(campaign_id)
        preview = preview_recipients(campaign_id)
        data = preview.data || {}
        preview.with_data(
          count: data[:estimated_count] || 0,
          estimated_count: data[:estimated_count],
          subscribed_count: data[:subscribed_count],
          unsubscribed_count: data[:unsubscribed_count],
          suppressed_count: data[:suppressed_count]
        )
      end

      def preview_recipients(campaign_id)
        call(:preview_campaign_recipients, path: [campaign_id])
      end

      def validate(campaign_id)
        call(:validate_campaign, path: [campaign_id])
      end

      def mark_ready(campaign_id)
        call(:ready_campaign, path: [campaign_id])
      end

      def send(campaign_id)
        call(:send_campaign, path: [campaign_id])
      end

      # schedule(id, scheduled_at: Time, timezone: "Europe/Paris", send_immediately: false)
      def schedule(campaign_id, send_immediately: false, scheduled_at: nil, timezone: "UTC")
        body = { send_immediately: send_immediately, timezone: timezone || "UTC" }
        body[:scheduled_at] = scheduled_at.respond_to?(:iso8601) ? scheduled_at.iso8601 : scheduled_at unless scheduled_at.nil?
        call(:schedule_campaign, path: [campaign_id], body: body)
      end

      def reschedule(campaign_id, **options)
        schedule(campaign_id, **options)
      end

      def unschedule(campaign_id, timezone: nil)
        body = { send_immediately: false, scheduled_at: nil }
        body[:timezone] = timezone unless timezone.nil?
        update(campaign_id, body)
      end

      def send_now(campaign_id, timezone: "UTC")
        schedule(campaign_id, send_immediately: true, timezone: timezone)
      end

      def cancel_schedule(campaign_id)
        cancel(campaign_id)
      end

      def pause(campaign_id)
        call(:pause_campaign, path: [campaign_id])
      end

      def resume(campaign_id)
        call(:resume_campaign, path: [campaign_id])
      end

      def cancel(campaign_id)
        call(:cancel_campaign, path: [campaign_id])
      end

      def preview(campaign_id)
        call(:preview_campaign, path: [campaign_id])
      end

      def render(campaign_id)
        preview(campaign_id)
      end

      # Compact status summary.
      def status(campaign_id)
        response = get(campaign_id)
        response.with_data(Util.pick(response.data, *STATUS_KEYS))
      end

      def progress(campaign_id)
        call(:get_campaign_progress, path: [campaign_id])
      end

      def analytics(campaign_id)
        call(:campaign_analytics, path: [campaign_id])
      end

      def opens(campaign_id)
        slice(campaign_id, :opened, :unique_opens, :open_rate)
      end

      def clicks(campaign_id)
        slice(campaign_id, :clicked, :unique_clicks, :click_rate)
      end

      def bounces(campaign_id)
        slice(campaign_id, :bounced, :bounce_rate)
      end

      def complaints(campaign_id)
        slice(campaign_id, :complained, :complaint_rate)
      end

      def unsubscribes(campaign_id)
        slice(campaign_id, :unsubscribed, :unsubscribe_rate)
      end

      def deliveries(campaign_id)
        slice(campaign_id, :delivered, :delivery_rate, :sent, :failed)
      end

      def delivery(campaign_id)
        slice(campaign_id, :recipients, :queued, :sent, :delivered, :failed,
              :delivery_rate, :failure_rate, :average_delivery_time_seconds)
      end

      def links(campaign_id)
        call_list(:campaign_links, path: [campaign_id])
      end

      def events(campaign_id)
        call_list(:campaign_events, path: [campaign_id])
      end

      def activity(campaign_id)
        call_list(:campaign_activities, path: [campaign_id])
      end

      def timeline(campaign_id)
        call_list(:campaign_timeline, path: [campaign_id])
      end

      def recipients(campaign_id, params = nil, **query)
        call_list(:campaign_recipients, path: [campaign_id], query: merge_params(params, query))
      end

      def add_segment(campaign_id, segment_id)
        update(campaign_id, segment_uuid: segment_id)
      end

      def add_audience(campaign_id, audience_id)
        add_segment(campaign_id, audience_id)
      end

      def remove_audience(campaign_id)
        remove_segment(campaign_id)
      end

      def remove_segment(campaign_id)
        update(campaign_id, segment_uuid: nil)
      end

      private

      def slice(campaign_id, *keys)
        response = analytics(campaign_id)
        response.with_data(Util.pick(response.data, *keys))
      end
    end
  end
end
