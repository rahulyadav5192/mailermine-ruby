# Contacts and audiences

Contacts are the people you send marketing email to. You group them with **lists**
(membership you manage), **tags** (labels), and **segments** (rules evaluated live). An
**audience** is a list or a segment, whichever a campaign targets. Full example:
[`examples/contacts.rb`](../examples/contacts.rb).

## Contacts

```ruby
# create raises ValidationError if the email exists in the project; upsert updates it instead.
contact = client.contacts.upsert(
  email: "ada@example.com",
  first_name: "Ada",
  last_name: "Lovelace",
  tag_names: ["beta"],             # created if missing
  list_ids: [newsletter_id],
  metadata: { plan: "pro" },
  custom_fields: { company: "Analytical Engines" }
).data

client.contacts.get(contact_id)
client.contacts.identify("ada@example.com") # look up by email
client.contacts.update(contact_id, last_name: "King")
client.contacts.unsubscribe(contact_id)
client.contacts.subscribe(contact_id)
client.contacts.delete(contact_id)
```

`upsert` searches for the email first (case-insensitively), then updates or creates, so it
makes two requests.

### Listing and searching

```ruby
contacts = client.contacts.list(status: "active", subscribed: true, tag_name: "vip",
                                sort: "created_at", direction: "desc", per_page: 100)
contacts.each { |c| puts c[:email] }

client.contacts.search("lovelace")
```

### Pagination

List methods return a `MailerMine::Collection`: it's `Enumerable` (`each`, `map`,
`first`, `size`, `[]`), and `pagination` has `current_page`, `per_page`, `total`,
`last_page`, `next_page?` and `previous_page?`.

```ruby
page = 1
loop do
  contacts = client.contacts.list(per_page: 100, page: page)
  contacts.each { |c| process(c) }
  break unless contacts.pagination.next_page?

  page += 1
end
```

## Lists

```ruby
list = client.lists.create(name: "Newsletter", color: "#4f46e5").data
client.lists.add_contact(list[:id], [contact_id_1, contact_id_2]) # one ID or an array
client.lists.remove_contact(list[:id], contact_id_2)
client.lists.list(search: "news")
```

## Tags

```ruby
tag = client.tags.create(name: "vip").data
client.tags.assign(contact_ids: ids, tag_ids: tag[:id]) # IDs or arrays
client.tags.remove(contact_ids: ids, tag_ids: tag[:id])
```

## Segments

A segment is a rule tree that is evaluated whenever it is used, so membership stays
current.

```ruby
segment = client.segments.create(
  name: "Engaged VIPs",
  rules: {
    logic: "and", # or "or"
    rules: [
      { field: "subscribed", operator: "equals", value: true },
      { field: "tags", operator: "in", value: %w[vip beta] },
      { field: "created_at", operator: "after", value: "2026-01-01" }
    ]
  }
).data

# How many contacts match right now (and a sample):
client.segments.preview(segment[:id]).data[:count]

# Preview rules before saving them: pass nil as the ID.
client.segments.preview(nil, logic: "and", rules: [{ field: "status", operator: "equals", value: "active" }])
```

**Fields:** `email`, `first_name`, `last_name`, `status`, `subscribed`, `source`,
`created_at`, `updated_at`, `lists`, `tags`, `quality_score`, `quality_status`,
`disposable`, `role_account`, `verification_status`, and your custom field keys.

**Operators:** `equals`, `not_equals`, `contains`, `starts_with`, `ends_with`,
`greater_than`, `less_than`, `is_empty`, `is_not_empty`, `in`, `not_in`, `between`,
`before`, `after`.

## Audiences

Audiences give lists and segments one interface. `source` is `"list"` or `"segment"`.

```ruby
client.audiences.list                                     # lists and segments together
client.audiences.create(source: "list", name: "Webinar signups")
client.audiences.create(source: "segment", name: "Active", rules: { logic: "and", rules: [] })
client.audiences.contacts("segment", segment_id, per_page: 50)
client.audiences.add_contacts(list_id, contact_id)        # lists only
```

## Importing a CSV

Full example: [`examples/import_export.rb`](../examples/import_export.rb).

```ruby
job = File.open("contacts.csv") { |file| client.imports.create(file: file) }.data
# file: also accepts the CSV as a String (pass filename: then).

# Map each CSV column header to a contact field.
client.imports.configure(
  job[:id],
  field_mappings: {
    "Email" => "email",
    "First name" => "first_name",
    "Company" => "company",
    "Tags" => "tags",
    "Internal" => "ignore"
  },
  duplicate_strategy: "update", # skip, update, merge_empty, create_duplicate
  create_missing_tags: true
)
client.imports.start(job[:id])

client.imports.status(job[:id])[:status] # poll until "completed" or "failed"
```

Mapping targets: `email` (required), `first_name`, `last_name`, `phone`, `company`,
`country`, `city`, `state`, `job_title`, `birthday`, `audience`, `tags`, `status` (also
sets the subscription), `custom:<field-uuid>`, or `ignore`.

`imports.cancel` always raises `MailerMine::ApiError` with status 405: the API has no
endpoint to cancel an import (the method exists for parity with the other SDKs). An import
that has not been started does nothing until you call `start`.

## Exporting

```ruby
export = client.exports.create(subscribed: true).data
sleep 2 until client.exports.status(export[:id])[:status] == "completed"
File.write("contacts.csv", client.exports.download(export[:id]).data) # CSV text
```
