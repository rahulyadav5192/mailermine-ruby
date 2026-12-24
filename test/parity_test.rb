# frozen_string_literal: true

require_relative "test_helper"

class ParityTest < Minitest::Test
  # The Node SDK's public method list (the cross-SDK parity reference).
  NODE_PUBLIC_API = {
    "emails" => %w[send list get events],
    "projects" => %w[create list get update delete],
    "apiKeys" => %w[create list get update delete rotate reveal],
    "domains" => %w[create list get verify dnsRecords status delete],
    "templates" => %w[create list get update preview duplicate test delete],
    "contacts" => %w[create upsert list get update delete search identify subscribe unsubscribe],
    "lists" => %w[create list get update delete addContact removeContact],
    "segments" => %w[create list get update delete preview],
    "tags" => %w[create list get update delete assign remove],
    "audiences" => %w[create list get update delete contacts addContacts removeContacts],
    "campaigns" => %w[
      create list get update delete duplicate archive restore setSubject setSender setReplyTo
      setPreheader setTemplate recipientCount previewRecipients validate markReady send schedule
      reschedule unschedule sendNow cancelSchedule pause resume cancel preview render status progress
      analytics opens clicks bounces complaints unsubscribes deliveries delivery links events activity
      timeline recipients addSegment addAudience removeAudience removeSegment
    ],
    "analytics" => %w[
      overview deliveries opens clicks bounces complaints unsubscribes usage activity messages
      engagement campaigns domains projects providers
    ],
    "events" => %w[list get timeline history message],
    "messages" => %w[list get search filter events timeline],
    "webhooks" => %w[
      create list get update delete test rotateSecret enable disable deliveries delivery logs
      failures replay retry verify verifyHeaders
    ],
    "suppressions" => %w[list get add remove restore check],
    "imports" => %w[list create status configure start cancel],
    "exports" => %w[create status download]
  }.freeze

  # Spec operations no SDK wraps yet, identical in every SDK.
  UNWRAPPED_OPERATIONS = %i[
    bulk_add_contacts_to_list bulk_delete_contacts bulk_restore_contacts bulk_update_contacts
    count_segment create_custom_field delete_custom_field download_contact_import_failures
    get_custom_field list_custom_fields preview_published_template remove_contacts_from_list
    remove_contacts_from_list_legacy restore_contact update_custom_field
  ].freeze

  def snake(name)
    name.gsub(/([a-z\d])([A-Z])/, '\1_\2').downcase
  end

  def test_every_resource_matches_the_node_sdk
    client = MailerMine::Client.new(api_key: "k")
    NODE_PUBLIC_API.each do |resource, methods|
      object = client.public_send(snake(resource))
      have = object.class.public_instance_methods(false).map(&:to_s).sort
      want = methods.map { |m| snake(m) }.sort
      assert_equal want, have, "#{resource}: add a method to every SDK, or remove it"
    end
    assert_equal 174, NODE_PUBLIC_API.values.sum(&:size)
  end

  def test_every_operation_is_wrapped_or_listed
    source = Dir[File.expand_path("../lib/mailermine/resources/*.rb", __dir__)].map { |f| File.read(f) }.join
    used = source.scan(/:([a-z_]+)\b/).flatten.map(&:to_sym).uniq & MailerMine::Generated::OPERATIONS.keys
    unused = (MailerMine::Generated::OPERATIONS.keys - used).sort
    assert_equal UNWRAPPED_OPERATIONS.sort, unused,
                 "A new spec operation needs a method in every SDK (or an entry in UNWRAPPED_OPERATIONS)"
  end

  def test_generated_operations_are_current
    skip "openapi.json not present" unless File.exist?(File.expand_path("../openapi.json", __dir__))

    spec = JSON.parse(File.read(File.expand_path("../openapi.json", __dir__)))
    ids = spec["paths"].values.flat_map { |item| %w[get post put patch delete].map { |m| item.dig(m, "operationId") } }.compact
    assert_equal ids.sort, MailerMine::Generated::OPERATIONS.values.map { |op| op[:id] }.sort,
                 "run `ruby scripts/generate.rb`"
  end
end
