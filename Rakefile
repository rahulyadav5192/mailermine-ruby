# frozen_string_literal: true

require "rake/testtask"

Rake::TestTask.new(:test) do |t|
  t.libs << "test" << "lib"
  t.test_files = FileList["test/**/*_test.rb"]
  t.warning = false
end

desc "Regenerate lib/mailermine/generated from openapi.json"
task :generate do
  ruby "scripts/generate.rb"
end

task default: :test
