# frozen_string_literal: true

# Uploads a CSV of contacts, maps its columns, starts the import, then exports
# all subscribed contacts back to CSV.
#
#   ruby examples/import_export.rb contacts.csv

require "mailermine"

path = ARGV.fetch(0) { abort "usage: import_export.rb <contacts.csv>" }
client = MailerMine::Client.new

job = File.open(path) { |file| client.imports.create(file: file) }.data

# Map each CSV column header to a contact field; "ignore" skips a column.
client.imports.configure(
  job[:id],
  field_mappings: { "Email" => "email", "First name" => "first_name", "Last name" => "last_name", "Notes" => "ignore" },
  duplicate_strategy: "update" # skip, update (default), merge_empty or create_duplicate
)
client.imports.start(job[:id])

loop do
  status = client.imports.status(job[:id]).data
  puts "import #{status[:status]}: #{status[:progress]}%"
  break if %w[completed failed].include?(status[:status])

  sleep 2
end

export = client.exports.create(subscribed: true).data
sleep 2 until client.exports.status(export[:id])[:status] == "completed"

File.write("export.csv", client.exports.download(export[:id]).data)
puts "wrote export.csv"
