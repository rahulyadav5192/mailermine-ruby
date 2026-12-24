# frozen_string_literal: true

require_relative "test_helper"

class TransportTest < Minitest::Test
  UUID_V4 = /\A[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\z/.freeze

  def test_client_validates_configuration
    assert_raises(ArgumentError) { MailerMine::Client.new(api_key: " ") }
    with_env("MAILERMINE_API_KEY" => nil) { assert_raises(ArgumentError) { MailerMine::Client.new } }
    assert_raises(ArgumentError) { MailerMine::Client.new(api_key: "k", base_url: "nope") }
    assert_raises(ArgumentError) { MailerMine::Client.new(api_key: "k", timeout: 0) }
    assert_raises(ArgumentError) { MailerMine::Client.new(api_key: "k", max_retries: -1) }
    assert_raises(ArgumentError) { MailerMine::Client.new(api_key: "k", max_retries: 1.5) }
    assert_raises(ArgumentError) { MailerMine::Client.new(api_key: "k", max_retry_delay: -1) }
    client = MailerMine::Client.new(" k ", base_url: "https://example.com/api/v1//")
    assert_equal "k", client.api_key
    assert_equal "https://example.com/api/v1", client.base_url
  end

  def test_client_reads_environment
    with_env("MAILERMINE_API_KEY" => "env_key", "MAILERMINE_BASE_URL" => "https://staging.example.com/api/v1") do
      client = MailerMine::Client.new
      assert_equal "env_key", client.api_key
      assert_equal "https://staging.example.com/api/v1", client.base_url
      assert_equal "explicit", MailerMine::Client.new(api_key: "explicit").api_key
    end
    with_env("MAILERMINE_API_KEY" => "k", "MAILERMINE_BASE_URL" => nil) do
      assert_equal MailerMine::Client::DEFAULT_BASE_URL, MailerMine::Client.new.base_url
    end
  end

  def with_env(values)
    saved = values.keys.map { |k| [k, ENV[k]] }.to_h
    values.each { |k, v| ENV[k] = v }
    yield
  ensure
    saved.each { |k, v| ENV[k] = v }
  end

  def test_sends_auth_headers_and_query
    api = fake_api(&json(200, page([])))
    client_for(api).domains.list(search: "acme", per_page: 5, page: nil)
    req = api.last
    assert_equal "Bearer mailermine_test_key", req.headers["authorization"]
    assert_equal "mailermine-ruby/#{MailerMine::VERSION}", req.headers["user-agent"]
    assert_equal "application/json", req.headers["accept"]
    assert_equal "/api/v1/domains", req.path
    assert_equal "acme", req.param("search")
    assert_equal "5", req.param("per_page")
    assert_nil req.param("page"), "nil params must be omitted"
  end

  def test_send_adds_idempotency_key_and_reuses_it_across_retries
    calls = 0
    api = fake_api do |_req|
      calls += 1
      calls == 1 ? [503, {}, { message: "busy" }] : [202, {}, ok(uuid: "msg_1", status: "queued")]
    end
    response = client_for(api, max_retries: 2).emails.send(
      from: "a@acme.com", to: "b@example.com", subject: "Hi", html: "<p>x</p>"
    )
    assert_equal "msg_1", response.data[:uuid]
    assert_equal "msg_1", response[:uuid]
    first, second = api.requests.map { |r| r.headers["idempotency-key"] }
    assert_match UUID_V4, first
    assert_equal first, second
    assert_equal ["b@example.com"], api.requests.first.json["to"], "a string recipient becomes an array"
  end

  def test_send_uses_caller_idempotency_key_and_validates_it
    api = fake_api(&json(202, ok(uuid: "m")))
    client = client_for(api)
    client.emails.send({ from: "a@b.co", to: ["c@d.co"] }, idempotency_key: "order-42")
    assert_equal "order-42", api.last.headers["idempotency-key"]
    assert_raises(ArgumentError) { client.emails.send({ from: "a" }, idempotency_key: "") }
    assert_raises(ArgumentError) { client.emails.send({ from: "a" }, idempotency_key: "k" * 256) }
  end

  def test_string_keyed_params_work
    api = fake_api(&json(202, ok(uuid: "m")))
    client_for(api).emails.send("from" => "a@b.co", "to" => "c@d.co", "subject" => "S")
    body = api.last.json
    assert_equal ["c@d.co"], body["to"]
    assert_equal "S", body["subject"]
  end

  def test_post_without_idempotency_key_is_not_retried_on_503
    api = fake_api(&json(503, { message: "busy" }))
    error = assert_raises(MailerMine::ApiError) { client_for(api, max_retries: 3).domains.create(domain: "acme.com") }
    assert_equal 503, error.status
    assert error.retryable?
    assert_equal 1, api.count
  end

  def test_get_is_retried_on_502
    calls = 0
    api = fake_api do |_req|
      calls += 1
      calls < 3 ? [502, {}, { message: "bad gateway" }] : [200, {}, ok(id: "d1")]
    end
    assert_equal "d1", client_for(api, max_retries: 2).domains.get("d1").data[:id]
    assert_equal 3, calls
  end

  def test_429_is_retried_then_raised_as_rate_limit_error
    headers = { "Retry-After" => "0", "X-RateLimit-Limit" => "60", "X-RateLimit-Remaining" => "0",
                "X-RateLimit-Reset" => "4102444800" }
    api = fake_api(&json(429, { message: "Too many requests" }, headers))
    client = client_for(api, max_retries: 2, max_retry_delay: 1)
    error = assert_raises(MailerMine::RateLimitError) { client.domains.create(domain: "acme.com") }
    assert_equal 3, api.count, "429 is retried even for POST"
    assert_equal 0, error.retry_after
    assert_equal 60, error.rate_limit.limit
    refute_nil error.rate_limit.resets_at
    assert_equal 0, client.rate_limit.remaining
  end

  def test_429_with_long_retry_after_is_not_retried
    api = fake_api(&json(429, { message: "slow down" }, "Retry-After" => "120"))
    error = assert_raises(MailerMine::RateLimitError) { client_for(api, max_retries: 3, max_retry_delay: 1).domains.list }
    assert_equal 120, error.retry_after
    assert_equal 1, api.count
  end

  def test_network_errors_raise_api_error_with_status_zero
    api = fake_api
    url = api.url
    api.stop
    client = MailerMine::Client.new(api_key: "k", base_url: url, max_retries: 1, max_retry_delay: 0)
    error = assert_raises(MailerMine::ApiError) { client.domains.get("d1") }
    assert_equal 0, error.status
  end

  def test_rate_limit_is_captured_on_success
    api = fake_api(&json(200, ok(id: "p"), "X-RateLimit-Limit" => "100", "X-RateLimit-Remaining" => "99"))
    client = client_for(api)
    assert_nil client.rate_limit
    response = client.projects.get("p")
    assert_equal 99, response.rate_limit.remaining
    assert_equal 100, client.rate_limit.limit
    assert_nil client.rate_limit.resets_at
    assert_equal 0, client.rate_limit.seconds_until_reset
  end

  def test_empty_path_parameter_raises_validation_error_without_a_request
    api = fake_api
    error = assert_raises(MailerMine::ValidationError) { client_for(api).domains.get(" ") }
    assert_equal 422, error.status
    assert_equal ["The domain field is required."], error.errors["domain"]
    assert_equal 0, api.count
  end

  def test_path_segments_are_escaped
    api = fake_api(&json(200, ok({})))
    client_for(api).domains.get("a/b c")
    assert_equal "/api/v1/domains/a%2Fb%20c", api.last.path
  end

  def test_global_client
    MailerMine.configure do |config|
      config.api_key = "global_key"
      config.client_options = { max_retries: 5 }
    end
    assert_equal "global_key", MailerMine.client.api_key
    assert_equal 5, MailerMine.client.max_retries
    MailerMine.api_key = "other"
    assert_equal "other", MailerMine.client.api_key
  ensure
    MailerMine.api_key = nil
    MailerMine.client_options = {}
  end
end
