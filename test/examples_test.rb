# frozen_string_literal: true

require_relative "test_helper"
require "open3"
require "rbconfig"
require "stringio"
require "tempfile"

# Runs every script in examples/ against the fake API, so the documented code
# keeps working as the SDK changes.
class ExamplesTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)

  # A record with every field the examples read.
  ITEM = {
    id: "id_1", uuid: "id_1", email: "ada@example.com", status: "completed", progress: 100,
    subject: "Hi Ada", count: 3, valid: true, errors: [], verified: true, dkim_status: "verified",
    spf_status: "verified", masked_key: "mailermine_ab…", delivered: 10, openRate: 40.0, clickRate: 5.0,
    totals: { sent: 12, delivered: 10, opened: 4, clicked: 1, bounced: 1, complained: 0 },
    providers: [{ provider: "ses", sent: 12 }],
    dns_records: [{ record_type: "TXT", record_name: "mm._domainkey.mail.acme.com", record_value: "v=DKIM1; p=abc" }]
  }.freeze
  LIST = %r{/contacts\z}.freeze

  def respond(req)
    return [200, { "Content-Type" => "text/csv" }, "email\nada@example.com\n"] if req.path.end_with?("/download")
    return [200, {}, page([ITEM])] if req.method == "GET" && req.path =~ LIST

    [200, {}, ok(ITEM)]
  end

  def run_example(name, *args, api: nil)
    api ||= fake_api { |req| respond(req) }
    env = { "MAILERMINE_API_KEY" => "mailermine_test_key", "MAILERMINE_BASE_URL" => api.url }
    Dir.mktmpdir do |dir|
      out, err, status = Open3.capture3(env, RbConfig.ruby, "-I", File.join(ROOT, "lib"),
                                        File.join(ROOT, "examples", name), *args, chdir: dir)
      assert status.success?, "#{name} failed:\n#{out}\n#{err}"
      yield out, api, dir if block_given?
    end
    api
  end

  def paths(api)
    api.requests.map { |r| "#{r.method} #{r.path.sub('/api/v1', '')}" }
  end

  def test_send_email
    run_example("send_email.rb", "you@example.com") do |out, api|
      assert_includes out, "queued id_1"
      sent = api.requests.first
      assert_equal "order-1042-receipt", sent.headers["idempotency-key"]
      assert_equal ["you@example.com"], sent.json["to"]
      assert_equal "receipt.txt", sent.json["attachments"][0]["filename"]
      assert_equal "GET /delivery-logs/id_1", paths(api).last
    end
  end

  def test_templates
    run_example("templates.rb") do |out, api|
      assert_includes out, "rendered subject: Hi Ada"
      assert_equal ["POST /templates", "POST /templates/id_1/preview", "POST /templates/id_1/test", "POST /emails"], paths(api)
      assert_equal "id_1", api.last.json["template_id"]
    end
  end

  def test_domains
    run_example("domains.rb", "mail.acme.com") do |out, api|
      assert_includes out, "verified=true"
      assert_match(/TXT\s+mm\._domainkey\.mail\.acme\.com\s+v=DKIM1/, out)
      # dns_records reads the records from the domain, as in every SDK.
      assert_equal ["POST /domains", "GET /domains/id_1", "POST /domains/id_1/verify"], paths(api)
    end
  end

  def test_contacts
    run_example("contacts.rb") do |out, api|
      assert_includes out, "active contacts: 3"
      assert_includes paths(api), "POST /segments/preview"
      assert_includes paths(api), "POST /tags/bulk-assign"
      assert_includes paths(api), "POST /lists/id_1/contacts"
    end
  end

  def test_campaign
    run_example("campaign.rb", "tpl_1", "seg_1") do |out, api|
      assert_includes out, "open rate 40.0%"
      assert_includes paths(api), "POST /campaigns/id_1/schedule"
      assert_equal "Europe/London", api.requests.find { |r| r.path.end_with?("/schedule") }.json["timezone"]
    end
  end

  def test_analytics
    run_example("analytics.rb") do |out, api|
      assert_includes out, "sent 12, delivered 10"
      assert_equal ["GET /analytics/messages", "GET /analytics/providers"], paths(api)
      refute_nil api.last.param("from")
    end
  end

  def test_errors
    api = fake_api { [422, {}, { success: false, message: "Invalid.", errors: { to: ["The to field must be a valid email."] } }] }
    run_example("errors.rb", api: api) { |out| assert_includes out, "to: The to field must be a valid email." }
  end

  def test_import_export
    csv = Tempfile.new(["contacts", ".csv"])
    csv.write("Email,First name\nada@example.com,Ada\n")
    csv.close
    run_example("import_export.rb", csv.path) do |out, api, dir|
      assert_includes out, "import completed: 100%"
      config = api.requests.find { |r| r.path.end_with?("/config") }.json
      assert_equal({ "Email" => "email", "First name" => "first_name", "Last name" => "last_name", "Notes" => "ignore" },
                   config["field_mappings"])
      assert_equal "email\nada@example.com\n", File.read(File.join(dir, "export.csv"))
    end
  ensure
    csv&.unlink
  end

  def test_api_keys
    run_example("api_keys.rb", "proj_1") do |_out, api|
      assert_equal ["emails.send"], api.requests.first.json["scopes"]
      assert_equal "POST /projects/proj_1/api-keys/id_1/rotate", paths(api).last
    end
  end

  def test_webhook_handler
    require File.join(ROOT, "examples", "webhook_handler")
    body = '{"type":"email.bounced","email":{"to":"ada@example.com"}}'
    timestamp = Time.now.to_i.to_s
    signature = "sha256=" + OpenSSL::HMAC.hexdigest("SHA256", "whsec_test", "#{timestamp}.#{body}")
    env = { "rack.input" => StringIO.new(body), "HTTP_X_MAILERMINE_SIGNATURE" => signature,
            "HTTP_X_MAILERMINE_TIMESTAMP" => timestamp }
    _, err = capture_io { assert_equal 204, WebhookHandler.new("whsec_test").call(env).first }
    assert_includes err, "stop emailing ada@example.com"
    env["rack.input"] = StringIO.new(body)
    assert_equal 401, WebhookHandler.new("wrong").call(env).first
  end
end
