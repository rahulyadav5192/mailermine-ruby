# frozen_string_literal: true


module MailerMine
  # Sends Mail::Message objects (ActionMailer, or the mail gem directly)
  # through the MailerMine API.
  #
  # Rails: the Railtie registers it, so
  #
  #   # config/environments/production.rb
  #   config.action_mailer.delivery_method = :mailermine
  #   config.action_mailer.mailermine_settings = { api_key: ENV["MAILERMINE_API_KEY"] }
  #
  # (or set MailerMine.api_key in an initializer and omit the settings).
  #
  # The mail gem:
  #
  #   Mail.defaults { delivery_method MailerMine::Mailer, api_key: ENV["MAILERMINE_API_KEY"] }
  #
  # MailerMine options travel as headers, which are removed before sending:
  #
  #   mail(to: user.email, subject: "Receipt",
  #        "X-MailerMine-Tags" => "billing,receipt",
  #        "X-MailerMine-Metadata" => { order_id: order.id }.to_json,
  #        "X-MailerMine-Idempotency-Key" => "receipt-#{order.id}",
  #        "X-MailerMine-Track-Opens" => "false")
  #
  # Any other X-* header you set is forwarded as a custom header (needs the
  # allow_custom_headers plan capability). The queued message's UUID is stored
  # on the message as X-MailerMine-Message-Id after delivery.
  class Mailer
    CONTROL_HEADERS = {
      "x-mailermine-tags" => :tags,
      "x-mailermine-metadata" => :metadata,
      "x-mailermine-template-id" => :template_id,
      "x-mailermine-variables" => :variables,
      "x-mailermine-idempotency-key" => :idempotency_key,
      "x-mailermine-track-opens" => :track_opens,
      "x-mailermine-track-clicks" => :track_clicks
    }.freeze

    attr_accessor :settings

    def initialize(settings = {})
      @settings = settings || {}
    end

    # @return [MailerMine::Response]
    def deliver!(mail)
      params, idempotency_key = self.class.build_params(mail)
      response = client.emails.send(params, idempotency_key: idempotency_key)
      uuid = response.data.is_a?(Hash) ? (response.data[:uuid] || response.data[:id]) : nil
      mail["X-MailerMine-Message-Id"] = uuid.to_s if uuid && mail.respond_to?(:[]=)
      response
    end

    # Convert a Mail::Message to send-email params.
    # @return [Array(Hash, String)] params and the idempotency key (or nil)
    def self.build_params(mail)
      control = {}
      custom = {}
      each_header(mail) do |name, value|
        key = name.to_s.downcase
        if CONTROL_HEADERS.key?(key)
          control[CONTROL_HEADERS[key]] = value
        elsif key.start_with?("x-") && key != "x-mailermine-message-id"
          custom[name.to_s] = value
        end
      end

      params = {
        from: header_value(mail, :from) || Array(mail.from).first,
        to: Array(mail.to),
        subject: mail.subject
      }
      params[:cc] = Array(mail.cc) unless Array(mail.cc).empty?
      params[:bcc] = Array(mail.bcc) unless Array(mail.bcc).empty?
      params[:reply_to] = Array(mail.reply_to).first unless Array(mail.reply_to).empty?

      html, text = bodies(mail)
      params[:html] = html if html
      params[:text] = text if text

      attachments = Array(mail.respond_to?(:attachments) ? mail.attachments : []).map do |file|
        attachment = { filename: file.filename.to_s, content: [file.decoded.to_s].pack("m0") } # strict Base64; base64 is not a default gem from Ruby 3.4
        attachment[:content_type] = file.mime_type.to_s if file.respond_to?(:mime_type) && file.mime_type
        attachment
      end
      params[:attachments] = attachments unless attachments.empty?

      params[:tags] = control[:tags].split(",").map(&:strip).reject(&:empty?) if control[:tags]
      params[:metadata] = JSON.parse(control[:metadata]) if control[:metadata]
      params[:template_id] = control[:template_id] if control[:template_id]
      params[:variables] = JSON.parse(control[:variables]) if control[:variables]
      tracking = {}
      tracking[:opens] = truthy?(control[:track_opens]) if control.key?(:track_opens)
      tracking[:clicks] = truthy?(control[:track_clicks]) if control.key?(:track_clicks)
      params[:tracking] = tracking unless tracking.empty?
      params[:headers] = custom unless custom.empty?

      [params.reject { |_, v| v.nil? }, control[:idempotency_key]]
    end

    def self.bodies(mail)
      if mail.respond_to?(:multipart?) && mail.multipart?
        html = mail.html_part && mail.html_part.decoded
        text = mail.text_part && mail.text_part.decoded
        return [html, text]
      end
      body = mail.body.respond_to?(:decoded) ? mail.body.decoded : mail.body.to_s
      mime = mail.respond_to?(:mime_type) ? mail.mime_type.to_s : ""
      mime == "text/html" ? [body, nil] : [nil, body]
    end

    def self.each_header(mail, &block)
      return unless mail.respond_to?(:header)

      fields = mail.header.respond_to?(:fields) ? mail.header.fields : []
      fields.each { |field| block.call(field.name, field.value.to_s) }
    end

    # The From header as written ("Name <addr>"), so display names survive.
    def self.header_value(mail, name)
      field = mail[name] if mail.respond_to?(:[])
      value = field.respond_to?(:value) ? field.value : field
      value.nil? || value.to_s.empty? ? nil : value.to_s
    end

    def self.truthy?(value)
      !%w[false 0 no off].include?(value.to_s.strip.downcase)
    end
    private_class_method :bodies, :each_header, :header_value, :truthy?

    private

    def client
      return settings[:client] if settings[:client]

      options = settings.reject { |k, _| k == :client }
      options[:api_key] ||= MailerMine.api_key
      @client ||= Client.new(**options)
    end
  end
end
