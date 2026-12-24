# frozen_string_literal: true

require_relative "test_helper"

class ResourcesTest < Minitest::Test
  def test_list_returns_an_enumerable_collection_with_pagination
    api = fake_api(&json(200, page([{ id: "c1", email: "a@b.co" }], 2, 3)))
    contacts = client_for(api).contacts.list(subscribed: false, page: 2)
    assert_equal ["a@b.co"], contacts.map { |c| c[:email] }
    assert_equal 1, contacts.size
    assert contacts.pagination.next_page?
    assert contacts.pagination.previous_page?
    assert_equal "false", api.last.param("subscribed")
  end

  def test_list_without_meta_falls_back
    api = fake_api(&json(200, ok([{ id: "i1" }, { id: "i2" }])))
    p = client_for(api).imports.list.pagination
    assert_equal [1, 2, 2, 1], [p.current_page, p.per_page, p.total, p.last_page]
  end

  def test_delete_reports_deleted
    api = fake_api(&json(200, success: true, message: "Deleted.", data: nil))
    response = client_for(api).templates.delete("t1")
    assert_equal({ deleted: true }, response.data)
    assert_equal "Deleted.", response.message
    assert_equal "DELETE", api.last.method
  end

  def test_upsert_updates_an_existing_contact
    api = fake_api do |req|
      req.method == "GET" ? [200, {}, page([{ id: "c9", email: "ADA@example.com" }])] : [200, {}, ok(id: "c9")]
    end
    client_for(api).contacts.upsert(email: "ada@example.com", first_name: "Ada")
    lookup, update = api.requests
    assert_equal "ada@example.com", lookup.param("search")
    assert_equal "25", lookup.param("per_page")
    assert_equal ["PATCH", "/api/v1/contacts/c9"], [update.method, update.path]
    assert_equal "Ada", update.json["first_name"]
  end

  def test_upsert_creates_a_missing_contact
    api = fake_api do |req|
      req.method == "GET" ? [200, {}, page([{ id: "x", email: "other@example.com" }])] : [201, {}, ok(id: "new")]
    end
    assert_equal "new", client_for(api).contacts.upsert(email: "ada@example.com").data[:id]
    assert_equal "POST", api.last.method
    assert_raises(ArgumentError) { client_for(api).contacts.upsert(first_name: "No email") }
  end

  def test_identify_and_unsubscribe
    api = fake_api { |req| req.method == "GET" ? [200, {}, page([])] : [200, {}, ok(id: "c1")] }
    client = client_for(api)
    error = assert_raises(MailerMine::NotFoundError) { client.contacts.identify("nobody@example.com") }
    assert_equal 404, error.status
    client.contacts.unsubscribe("c1")
    assert_equal({ "subscribed" => false, "status" => "unsubscribed" }, api.last.json)
  end

  def test_campaign_create_applies_configuration_with_update
    api = fake_api(&json(200, ok(uuid: "camp_1", name: "News")))
    client_for(api).campaigns.create(name: "News", subject: "Hello", segment_uuid: "seg_1")
    create, update = api.requests
    assert_equal({ "name" => "News" }, create.json)
    assert_equal "/api/v1/campaigns/camp_1", update.path
    assert_equal({ "subject" => "Hello", "segment_uuid" => "seg_1" }, update.json)

    only = fake_api(&json(201, ok(uuid: "camp_2")))
    client_for(only).campaigns.create(name: "Only")
    assert_equal 1, only.count
    assert_raises(ArgumentError) { client_for(only).campaigns.create(subject: "No name") }
  end

  def test_campaign_helpers_send_explicit_nulls_and_schedule
    api = fake_api(&json(200, ok(uuid: "c")))
    campaigns = client_for(api).campaigns
    campaigns.remove_segment("c")
    assert_equal '{"segment_uuid":null}', api.last.body
    campaigns.unschedule("c")
    assert_equal({ "send_immediately" => false, "scheduled_at" => nil }, api.last.json)
    campaigns.schedule("c", scheduled_at: Time.utc(2027, 1, 2, 9))
    assert_equal({ "send_immediately" => false, "timezone" => "UTC", "scheduled_at" => "2027-01-02T09:00:00Z" }, api.last.json)
    campaigns.send_now("c", timezone: "Europe/Paris")
    assert_equal({ "send_immediately" => true, "timezone" => "Europe/Paris" }, api.last.json)
    campaigns.set_sender("c", "news@acme.com", "Acme")
    assert_equal({ "from_email" => "news@acme.com", "from_name" => "Acme" }, api.last.json)
    campaigns.set_sender("c", from_email: "x@acme.com")
    assert_equal({ "from_email" => "x@acme.com" }, api.last.json)
  end

  def test_campaign_slices_use_snake_case_keys
    api = fake_api(&json(200, ok(opened: 10, uniqueOpens: 8, openRate: 40.5, clicked: 3)))
    data = client_for(api).campaigns.opens("c").data
    assert_equal({ opened: 10, unique_opens: 8, open_rate: 40.5 }, data)
    assert_equal "/api/v1/campaigns/c/analytics", api.last.path
  end

  def test_campaign_status_and_recipient_count
    api = fake_api do |req|
      if req.path.end_with?("recipient-preview")
        [200, {}, ok(estimated_count: 120, subscribed_count: 100)]
      else
        [200, {}, ok(uuid: "c", status: "draft", name: "N", timezone: "UTC")]
      end
    end
    client = client_for(api)
    assert_equal({ uuid: "c", status: "draft", timezone: "UTC" }, client.campaigns.status("c").data)
    count = client.campaigns.recipient_count("c").data
    assert_equal 120, count[:count]
    assert_equal 100, count[:subscribed_count]
  end

  def test_analytics_slices
    api = fake_api do |req|
      case req.path
      when "/api/v1/analytics/messages"
        [200, {}, ok(totals: { sent: 5, delivered: 4, bounced: 1, opened: 2, clicked: 1, complained: 0 })]
      when "/api/v1/analytics/engagement"
        [200, {}, ok(opens: 3, unique_opens: 2, open_rate: 50, sent: 5, delivered: 4, ctr: 1)]
      when "/api/v1/analytics/overview"
        [200, {}, ok(emailsSent: 5, recentActivity: [{ id: "e1" }])]
      when "/api/v1/events"
        [200, {}, page([{ id: "e" }])]
      else [404, {}, { message: "nope" }]
      end
    end
    analytics = client_for(api).analytics
    usage = analytics.usage(from: "2026-12-01", to: "2026-12-24")
    assert_equal 6, usage.data.size
    assert_equal "2026-12-01", api.last.param("from")
    assert_equal({ opens: 3, unique_opens: 2, open_rate: 50, sent: 5, delivered: 4 }, analytics.opens.data)
    assert_equal [{ id: "e1" }], analytics.activity.to_a
    assert_equal 1, analytics.unsubscribes.data[:count]
    assert_equal "email.unsubscribed", api.last.param("event_type")
    assert_equal "100", api.last.param("per_page")
    analytics.messages(from: Time.utc(2026, 12, 1))
    assert_equal "2026-12-01T00:00:00Z", api.last.param("from")
    analytics.messages({ to: "2026-12-31" })
    assert_equal "2026-12-31", api.last.param("to")
  end

  def test_analytics_campaign_filter
    api = fake_api(&json(200, ok(bounced: 2, bounceRate: 1.5, sent: 9)))
    data = client_for(api).analytics.bounces(campaign: "camp").data
    assert_equal "/api/v1/campaigns/camp/analytics", api.last.path
    assert_equal({ bounced: 2, bounce_rate: 1.5 }, data)
  end

  def test_suppressions_check
    api = fake_api(&json(200, page([{ id: "s1", email: "x@example.com" }])))
    check = client_for(api).suppressions.check("  X@Example.com ")
    assert_equal({ email: "x@example.com", suppressed: true, suppression: { id: "s1", email: "x@example.com" } }, check.data)
    assert_equal "OK", check.message
    assert_equal "100", api.last.param("per_page")
    assert_raises(ArgumentError) { client_for(api).suppressions.check("nope") }
  end

  def test_imports_create_uploads_multipart
    api = fake_api(&json(201, ok(id: "imp_1")))
    client = client_for(api)
    assert_equal "imp_1", client.imports.create(file: "email\na@b.co\n").data[:id]
    req = api.last
    assert_match %r{\Amultipart/form-data; boundary=}, req.headers["content-type"]
    assert_includes req.body, 'name="file"; filename="contacts.csv"'
    assert_includes req.body, "email\na@b.co\n"
    error = assert_raises(MailerMine::ApiError) { client.imports.cancel("imp_1") }
    assert_equal 405, error.status
  end

  def test_exports_download_returns_csv
    api = fake_api { |_req| [200, { "Content-Type" => "text/csv" }, "email\na@b.co\n"] }
    assert_equal "email\na@b.co\n", client_for(api).exports.download("exp_1").data
    assert_equal "/api/v1/contacts/exports/exp_1/download", api.last.path
  end

  def test_audiences
    api = fake_api(&json(200, ok(id: "a")))
    audiences = client_for(api).audiences
    audiences.remove_contacts("list_1", %w[c1 c2])
    req = api.last
    assert_equal ["DELETE", "/api/v1/audiences/list/list_1/contacts"], [req.method, req.path]
    assert_equal %w[c1 c2], req.query_values("ids[]")
    audiences.create(source: "segment", name: "VIP")
    assert_equal "/api/v1/segments", api.last.path
    assert_equal({ "name" => "VIP", "rules" => { "logic" => "and", "rules" => [] } }, api.last.json)
    audiences.contacts("segment", "seg_9")
    assert_equal "seg_9", api.last.param("segment")
    audiences.update("segment", "seg_9", name: "N", color: "red")
    assert_equal({ "name" => "N" }, api.last.json)
    assert_raises(ArgumentError) { audiences.get("nope", "x") }
    assert_raises(ArgumentError) { audiences.add_contacts("l", []) }
  end

  def test_optional_bodies_are_omitted
    api = fake_api(&json(200, ok(id: "w")))
    webhooks = client_for(api).webhooks
    webhooks.test("w")
    assert_equal "", api.last.body
    assert_equal "application/json", api.last.headers["content-type"]
    webhooks.get("w")
    assert_nil api.last.headers["content-type"]
    webhooks.failures("w")
    assert_equal "failed", api.last.param("status")
  end

  def test_templates_test_falls_back_to_email
    api = fake_api(&json(202, ok(queued: true)))
    client_for(api).templates.test("t", email: "qa@example.com")
    assert_equal "qa@example.com", api.last.json["to"]
    assert_raises(ArgumentError) { client_for(api).templates.test("t") }
  end

  def test_domain_status_and_dns_records
    api = fake_api(&json(200, ok(id: "d", status: "active", verified: true, dkim_status: "verified", dns_records: [{ type: "TXT" }])))
    domains = client_for(api).domains
    status = domains.status("d").data
    assert_equal true, status[:verified]
    assert_equal "verified", status[:dkim_status]
    assert_equal [{ type: "TXT" }], domains.dns_records("d").data
  end

  def test_events_list_accepts_id_aliases
    api = fake_api(&json(200, page([])))
    client_for(api).events.list(campaign_id: "c1", message_id: "m1")
    assert_equal "c1", api.last.param("campaign")
    assert_equal "m1", api.last.param("message")
    assert_nil api.last.param("campaign_id")
  end
end
