# frozen_string_literal: true

require_relative "test_helper"

class WebhooksTest < Minitest::Test
  SECRET = "whsec_test"
  BODY = '{"id":"evt_1","type":"email.delivered"}'

  # Computed exactly as the server's WebhookSigningService does.
  def sign(timestamp, body = BODY, secret = SECRET)
    signed = timestamp.nil? ? body : "#{timestamp}.#{body}"
    "sha256=#{OpenSSL::HMAC.hexdigest('SHA256', secret, signed)}"
  end

  def test_verify
    now = Time.now.to_i.to_s
    sig = sign(now)
    assert MailerMine::Webhooks.verify(BODY, sig, SECRET, now)
    assert MailerMine::Webhooks.verify(BODY, sig.sub("sha256=", ""), SECRET, now)
    assert MailerMine::Webhooks.verify(BODY, sig.upcase.sub("SHA256=", "sha256="), SECRET, now)
    refute MailerMine::Webhooks.verify(BODY, sig, "other", now)
    refute MailerMine::Webhooks.verify("#{BODY} ", sig, SECRET, now)
    refute MailerMine::Webhooks.verify(BODY, "sha256=zz", SECRET, now)
    refute MailerMine::Webhooks.verify(BODY, "", SECRET, now)
    refute MailerMine::Webhooks.verify(BODY, sig, "", now)
    refute MailerMine::Webhooks.verify(BODY, sig, SECRET, "abc")
  end

  def test_tolerance_and_legacy
    old = (Time.now.to_i - 600).to_s
    refute MailerMine::Webhooks.verify(BODY, sign(old), SECRET, old)
    assert MailerMine::Webhooks.verify(BODY, sign(old), SECRET, old, 0)
    assert MailerMine::Webhooks.verify(BODY, sign(old), SECRET, old, 3600)
    assert MailerMine::Webhooks.verify(BODY, sign(nil), SECRET)
    refute MailerMine::Webhooks.verify(BODY, sign(nil), SECRET, Time.now.to_i.to_s)
  end

  def test_verify_headers
    now = Time.now.to_i.to_s
    assert MailerMine::Webhooks.verify_headers(BODY, { "X-MailerMine-Signature" => sign(now), "X-MailerMine-Timestamp" => now }, SECRET)
    assert MailerMine::Webhooks.verify_headers(BODY, { "x-relay-signature" => [sign(now)], "x-relay-timestamp" => [now] }, SECRET)
    rack_env = { "HTTP_X_MAILERMINE_SIGNATURE" => sign(now), "HTTP_X_MAILERMINE_TIMESTAMP" => now }
    assert MailerMine::Webhooks.verify_headers(BODY, rack_env, SECRET)
    refute MailerMine::Webhooks.verify_headers(BODY, { "X-MailerMine-Signature" => sign(nil) }, SECRET)

    client = MailerMine::Client.new(api_key: "k")
    assert client.webhooks.verify(BODY, sign(now), SECRET, now)
    assert client.webhooks.verify_headers(BODY, rack_env, SECRET)
  end
end
