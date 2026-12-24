# frozen_string_literal: true

require_relative "test_helper"

# Duck-typed stand-ins for Mail::Message, so the tests don't need the mail gem.
class FakeField
  attr_reader :name, :value

  def initialize(name, value)
    @name = name
    @value = value
  end
end

class FakePart
  def initialize(content)
    @content = content
  end

  def decoded
    @content
  end
end

class FakeAttachment
  attr_reader :filename, :mime_type

  def initialize(filename, content, mime_type)
    @filename = filename
    @content = content
    @mime_type = mime_type
  end

  def decoded
    @content
  end
end

class FakeMail
  attr_accessor :to, :cc, :bcc, :reply_to, :subject, :attachments
  attr_reader :assigned

  Header = Struct.new(:fields)

  def initialize(from:, headers: {}, html: nil, text: nil, **options)
    @from = from
    @html = html
    @text = text
    @fields = ([FakeField.new("From", from)] + headers.map { |k, v| FakeField.new(k, v) })
    @assigned = {}
    options.each { |k, v| public_send("#{k}=", v) }
    @attachments ||= []
  end

  def from
    [@from[/<(.+)>/, 1] || @from]
  end

  def [](name)
    @fields.find { |f| f.name.casecmp(name.to_s).zero? }
  end

  def []=(name, value)
    @assigned[name] = value
  end

  def header
    Header.new(@fields)
  end

  def multipart?
    !@html.nil? && !@text.nil?
  end

  def html_part
    @html && FakePart.new(@html)
  end

  def text_part
    @text && FakePart.new(@text)
  end

  def body
    FakePart.new(@html || @text)
  end

  def mime_type
    @html ? "text/html" : "text/plain"
  end
end

class MailerTest < Minitest::Test
  def test_build_params_maps_a_message
    mail = FakeMail.new(
      from: "Acme <hello@acme.com>", to: ["a@example.com"], cc: ["c@example.com"], reply_to: ["r@acme.com"],
      subject: "Receipt", html: "<p>Hi</p>", text: "Hi",
      attachments: [FakeAttachment.new("r.pdf", "PDF", "application/pdf")],
      headers: {
        "X-MailerMine-Tags" => "billing, receipt", "X-MailerMine-Metadata" => '{"order_id":42}',
        "X-MailerMine-Idempotency-Key" => "receipt-42", "X-MailerMine-Track-Opens" => "false",
        "X-Campaign" => "spring", "Message-ID" => "<x@y>"
      }
    )
    params, key = MailerMine::Mailer.build_params(mail)
    assert_equal "receipt-42", key
    assert_equal "Acme <hello@acme.com>", params[:from]
    assert_equal ["a@example.com"], params[:to]
    assert_equal ["c@example.com"], params[:cc]
    assert_equal "r@acme.com", params[:reply_to]
    assert_equal "<p>Hi</p>", params[:html]
    assert_equal "Hi", params[:text]
    assert_equal %w[billing receipt], params[:tags]
    assert_equal({ "order_id" => 42 }, params[:metadata])
    assert_equal({ opens: false }, params[:tracking])
    assert_equal({ "X-Campaign" => "spring" }, params[:headers])
    assert_equal [{ filename: "r.pdf", content: "UERG", content_type: "application/pdf" }], params[:attachments]
    refute params.key?(:bcc)
  end

  def test_single_part_text_message
    params, key = MailerMine::Mailer.build_params(FakeMail.new(from: "a@acme.com", to: ["b@x.co"], subject: "S", text: "plain"))
    assert_nil key
    assert_equal "plain", params[:text]
    refute params.key?(:html)
    refute params.key?(:headers)
  end

  def test_deliver_sends_through_the_api
    api = fake_api(&json(202, ok(uuid: "msg_9")))
    mailer = MailerMine::Mailer.new(client: client_for(api))
    mail = FakeMail.new(from: "a@acme.com", to: ["b@x.co"], subject: "S", html: "<b>x</b>",
                        headers: { "X-MailerMine-Idempotency-Key" => "k-1" })
    response = mailer.deliver!(mail)
    assert_equal "msg_9", response.data[:uuid]
    assert_equal "k-1", api.last.headers["idempotency-key"]
    assert_equal "<b>x</b>", api.last.json["html"]
    assert_equal "msg_9", mail.assigned["X-MailerMine-Message-Id"]
  end

  def test_deliver_uses_settings_api_key
    api = fake_api(&json(202, ok(uuid: "m")))
    mailer = MailerMine::Mailer.new(api_key: "settings_key", base_url: api.url, max_retries: 0)
    mailer.deliver!(FakeMail.new(from: "a@acme.com", to: ["b@x.co"], subject: "S", text: "t"))
    assert_equal "Bearer settings_key", api.last.headers["authorization"]
  end
end
