# frozen_string_literal: true

require_relative "lib/mailermine/version"

Gem::Specification.new do |spec|
  spec.name = "mailermine"
  spec.version = MailerMine::VERSION
  spec.authors = ["MailerMine"]
  spec.summary = "Official Ruby SDK for the MailerMine email API"
  spec.description = "Send transactional email, run campaigns, manage contacts and domains, and verify " \
                     "webhooks with MailerMine. Includes an ActionMailer delivery method."
  spec.homepage = "https://mailermine.com"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 2.6"

  spec.metadata = {
    "homepage_uri" => spec.homepage,
    "source_code_uri" => "https://github.com/rahulyadav5192/mailermine-ruby",
    "changelog_uri" => "https://github.com/rahulyadav5192/mailermine-ruby/blob/main/CHANGELOG.md",
    "documentation_uri" => "https://mailermine.com/docs/sdks-ruby",
    "rubygems_mfa_required" => "true"
  }

  spec.files = Dir["lib/**/*.rb", "README.md", "CHANGELOG.md", "LICENSE"]
  spec.require_paths = ["lib"]
end
