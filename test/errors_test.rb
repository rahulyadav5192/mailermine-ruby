# frozen_string_literal: true

require_relative "test_helper"

class ErrorsTest < Minitest::Test
  def error_for(status, body)
    api = fake_api(&json(status, body))
    assert_raises(MailerMine::ApiError) { client_for(api).domains.get("d1") }
  end

  def test_401
    error = error_for(401, message: "Invalid API key.")
    assert_instance_of MailerMine::AuthenticationError, error
    assert_equal "Invalid API key.", error.message
    refute error.retryable?
  end

  def test_403_missing_scope_is_a_plan_error
    error = error_for(403, message: "Missing scope", errors: { scope: ["domains.read"] })
    assert_instance_of MailerMine::MissingScopeError, error
    assert_kind_of MailerMine::PlanError, error
    assert_equal ["domains.read"], error.missing_scopes
    assert_equal ["emails.send"], error_for(403, message: "x", errors: { scope: "emails.send" }).missing_scopes
  end

  def test_403_plan
    assert_instance_of MailerMine::PlanError, error_for(403, message: "Upgrade your plan.")
  end

  def test_404_and_422
    assert_instance_of MailerMine::NotFoundError, error_for(404, message: "Not found.")
    error = error_for(422, message: "Invalid", errors: { to: ["The to field is required."], from: "bad" })
    assert_instance_of MailerMine::ValidationError, error
    assert_equal({ "to" => ["The to field is required."], "from" => ["bad"] }, error.errors)
  end

  def test_500_falls_back_to_reason_phrase
    error = error_for(500, {})
    assert_instance_of MailerMine::ApiError, error
    assert_equal "Internal Server Error", error.message
    assert error.retryable?
    assert error.is_retryable
  end

  def test_error_key_and_non_json_bodies
    assert_equal "Bad thing", error_for(400, error: "Bad thing").message
    error = error_for(500, "<html>oops</html>")
    assert_equal "<html>oops</html>", error.body
  end

  def test_all_errors_descend_from_mailermine_error
    [MailerMine::AuthenticationError, MailerMine::PlanError, MailerMine::MissingScopeError,
     MailerMine::NotFoundError, MailerMine::ValidationError, MailerMine::RateLimitError].each do |klass|
      assert klass <= MailerMine::ApiError
      assert klass <= MailerMine::Error
    end
  end
end
