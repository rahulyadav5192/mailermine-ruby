# frozen_string_literal: true

module MailerMine
  module Resources
    # Contacts.
    class Contacts < Base
      def create(params = nil, **attributes)
        call(:create_contact, body: merge_params(params, attributes))
      end

      # Update the contact with this email (matched case-insensitively) if it
      # exists, otherwise create it.
      def upsert(params = nil, **attributes)
        body = merge_params(params, attributes)
        email = (body[:email] || body["email"]).to_s
        raise ArgumentError, "The email field is required for upsert()." if email.strip.empty?

        existing = find_by_email(email)
        return call(:update_contact, path: [existing[:id]], body: body) if existing

        create(body)
      end

      def list(params = nil, **query)
        call_list(:list_contacts, query: merge_params(params, query))
      end

      def get(contact_id)
        call(:get_contact, path: [contact_id])
      end

      def update(contact_id, params = nil, **attributes)
        call(:update_contact, path: [contact_id], body: merge_params(params, attributes))
      end

      def delete(contact_id)
        call_delete(:delete_contact, path: [contact_id])
      end

      def search(query, params = nil, **options)
        list(merge_params(params, options).merge(search: query))
      end

      # The contact with this email.
      # @raise [MailerMine::NotFoundError] when there is none
      def identify(email)
        contact = find_by_email(email)
        raise NotFoundError.new("No contact found for email [#{email}].", status: 404) if contact.nil?

        Response.new(data: contact, message: "Contact identified.")
      end

      def subscribe(contact_id)
        update(contact_id, subscribed: true, status: "active")
      end

      def unsubscribe(contact_id)
        update(contact_id, subscribed: false, status: "unsubscribed")
      end

      private

      def find_by_email(email)
        list(search: email, per_page: 25).find { |c| c[:email].to_s.casecmp(email.to_s).zero? }
      end
    end

    # Static contact lists.
    class Lists < Base
      def create(params = nil, **attributes)
        call(:create_list, body: merge_params(params, attributes))
      end

      def list(params = nil, **query)
        call_list(:list_lists, query: merge_params(params, query))
      end

      def get(list_id)
        call(:get_list, path: [list_id])
      end

      def update(list_id, params = nil, **attributes)
        call(:update_list, path: [list_id], body: merge_params(params, attributes))
      end

      def delete(list_id)
        call_delete(:delete_list, path: [list_id])
      end

      # Add one contact id or an Array of ids.
      def add_contact(list_id, contact_ids)
        call(:add_contacts_to_list, path: [list_id], body: { ids: ids!(contact_ids) })
      end

      # Remove one contact id or an Array of ids.
      def remove_contact(list_id, contact_ids)
        call(:bulk_remove_contacts_from_list, path: [list_id], body: { ids: ids!(contact_ids) })
      end
    end

    # Dynamic segments.
    class Segments < Base
      def create(params = nil, **attributes)
        call(:create_segment, body: merge_params(params, attributes))
      end

      def list(params = nil, **query)
        call_list(:list_segments, query: merge_params(params, query))
      end

      def get(segment_id)
        call(:get_segment, path: [segment_id])
      end

      # Rules are optional.
      def update(segment_id, params = nil, **attributes)
        call(:update_segment, path: [segment_id], body: merge_params(params, attributes))
      end

      def delete(segment_id)
        call_delete(:delete_segment, path: [segment_id])
      end

      # Preview a saved segment, or ad-hoc rules when segment_id is nil.
      #
      #   client.segments.preview("seg_123")
      #   client.segments.preview(nil, { logic: "and", rules: [...] })
      def preview(segment_id = nil, rules = nil)
        return call(:preview_segment, path: [segment_id]) unless segment_id.nil? || segment_id.to_s.empty?
        raise ArgumentError, "Provide a segment id or rules when calling preview()." if rules.nil?

        call(:preview_segment_rules, body: { rules: rules })
      end
    end

    # Contact tags.
    class Tags < Base
      def create(params = nil, **attributes)
        call(:create_tag, body: merge_params(params, attributes))
      end

      def list(params = nil, **query)
        call_list(:list_tags, query: merge_params(params, query))
      end

      def get(tag_id)
        call(:get_tag, path: [tag_id])
      end

      def update(tag_id, params = nil, **attributes)
        call(:update_tag, path: [tag_id], body: merge_params(params, attributes))
      end

      def delete(tag_id)
        call_delete(:delete_tag, path: [tag_id])
      end

      # Tag contacts: assign(contact_ids: [...], tag_ids: [...]).
      def assign(contact_ids:, tag_ids:)
        call(:bulk_assign_tags, body: assignment(contact_ids, tag_ids))
      end

      # Untag contacts: remove(contact_ids: [...], tag_ids: [...]).
      def remove(contact_ids:, tag_ids:)
        call(:bulk_remove_tags, body: assignment(contact_ids, tag_ids))
      end

      private

      def assignment(contact_ids, tag_ids)
        {
          contact_ids: ids!(contact_ids, "The contact_ids field must contain at least one id."),
          tag_ids: ids!(tag_ids, "The tag_ids field must contain at least one id.")
        }
      end
    end

    # Unified catalog of lists and segments.
    class Audiences < Base
      SOURCES = %w[list segment].freeze

      # Create a list (default) or, with source: "segment", a segment. A segment
      # without rules gets an empty "and" group.
      def create(params = nil, **attributes)
        input = merge_params(params, attributes)
        source = (input[:source] || input["source"] || "list").to_s
        check_source!(source)
        name = input[:name] || input["name"]
        description = input.key?(:description) ? input[:description] : input["description"]
        if source == "segment"
          rules = input[:rules] || input["rules"] || { logic: "and", rules: [] }
          return call(:create_segment, body: compact(name: name, description: description, rules: rules))
        end

        color = input[:color] || input["color"]
        call(:create_list, body: compact(name: name, description: description, color: color))
      end

      def list(params = nil, **query)
        call_list(:list_audiences, query: merge_params(params, query))
      end

      def get(source, audience_id)
        check_source!(source)
        call(:get_audience, path: [source.to_s, audience_id])
      end

      # Update a list or segment. :color is ignored for segments, :rules for lists.
      def update(source, audience_id, params = nil, **attributes)
        check_source!(source)
        body = Util.symbolize(merge_params(params, attributes))
        if source.to_s == "segment"
          body.delete(:color)
          return call(:update_segment, path: [audience_id], body: body)
        end
        body.delete(:rules)
        call(:update_list, path: [audience_id], body: body)
      end

      def delete(source, audience_id)
        check_source!(source)
        source.to_s == "segment" ? call_delete(:delete_segment, path: [audience_id]) : call_delete(:delete_list, path: [audience_id])
      end

      # Contacts in an audience.
      def contacts(source, audience_id, params = nil, **query)
        check_source!(source)
        key = source.to_s == "segment" ? :segment : :list
        call_list(:list_contacts, query: merge_params(params, query).merge(key => audience_id))
      end

      # Add contacts to a list audience.
      def add_contacts(audience_id, contact_ids)
        call(:add_audience_members, path: ["list", audience_id], body: { ids: ids!(contact_ids) })
      end

      # Remove contacts from a list audience.
      def remove_contacts(audience_id, contact_ids)
        call(:remove_audience_members, path: ["list", audience_id], query: { "ids[]" => ids!(contact_ids) })
      end

      private

      def check_source!(source)
        raise ArgumentError, 'Audience source must be "list" or "segment".' unless SOURCES.include?(source.to_s)
      end

      def compact(hash)
        hash.reject { |_, v| v.nil? }
      end
    end

    # Contact import jobs.
    class Imports < Base
      def list
        call_list(:list_contact_imports)
      end

      # Upload a CSV of contacts.
      #
      #   client.imports.create(file: File.open("contacts.csv"))
      #   client.imports.create(file: csv_string, filename: "march.csv")
      #
      # @param file [IO, String] an IO (read fully) or the CSV content itself
      def create(file:, filename: nil)
        content = file.respond_to?(:read) ? file.read : file
        raise ArgumentError, "The file field must be an IO or a String." unless content.is_a?(String)

        name = filename || (file.respond_to?(:path) && file.path ? File.basename(file.path) : "contacts.csv")
        call(:import_contacts, file: Transport::FilePart.new("file", name, content, "text/csv"))
      end

      def status(import_id)
        call(:get_contact_import, path: [import_id])
      end

      # Set the column mapping and options.
      def configure(import_id, params = nil, **attributes)
        call(:configure_contact_import, path: [import_id], body: merge_params(params, attributes))
      end

      def start(import_id)
        call(:start_contact_import, path: [import_id])
      end

      # The API cannot cancel imports; this always raises ApiError (405).
      def cancel(import_id)
        raise ApiError.new("MailerMine does not support cancelling import [#{import_id}]. Poll status() instead.", status: 405)
      end
    end

    # Contact export jobs.
    class Exports < Base
      def create(params = nil, **attributes)
        call(:export_contacts, body: optional_body(merge_params(params, attributes)))
      end

      def status(export_id)
        call(:get_contact_export, path: [export_id])
      end

      # The finished export as CSV text.
      def download(export_id)
        call_text(:download_contact_export, path: [export_id])
      end
    end
  end
end
