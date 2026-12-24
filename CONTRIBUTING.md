# Contributing

Thanks for helping improve the MailerMine Ruby SDK.

## Generated code

`lib/mailermine/generated/operations.rb` is generated from `openapi.json` by
`scripts/generate.rb`. Don't edit it by hand: change the generator (or, for a spec error,
the API's OpenAPI exporter) and regenerate. CI fails if it is out of date.

## Setup

```bash
git clone https://github.com/rahulyadav5192/mailermine-ruby.git
cd mailermine-ruby
bundle install
bundle exec rake test
```

## Checks

CI runs these on Ruby 2.7 to 3.4:

```bash
ruby scripts/generate.rb && git diff --exit-code   # generated code is current
bundle exec rake test                             # includes running every example
gem build mailermine.gemspec
```

Run the tests with warnings on before opening a pull request; there should be none:

```bash
ruby -w -Ilib -Itest -e 'Dir["test/*_test.rb"].each { |f| require "./#{f}" }'
```

## Guidelines

- **Same behaviour in every SDK.** This SDK mirrors the Node, Python, PHP and Go SDKs.
  A new method, option or exception needs the same change in all of them; the parity test
  (`test/parity_test.rb`) enforces the method list.
- **New spec operations** fail `test_every_operation_is_wrapped_or_listed` until they are
  wrapped or added to `UNWRAPPED_OPERATIONS`.
- **Ruby 2.6 compatible.** No `...` forwarding, endless methods, hash shorthand,
  `Hash#except` or `filter_map`. Public methods take `(params = nil, **keywords)` so they
  behave the same under Ruby 2 and 3.
- **Tests:** every change needs a test against the fake API (`test/test_helper.rb`); every
  new endpoint needs a row in `test/routes_test.rb`. If you change a public method, update
  `examples/` and `test/examples_test.rb`.
- **Docs:** update `README.md`, the relevant guide in `docs/`, `docs/reference.md` and
  `CHANGELOG.md` (under *Unreleased*).
- **No runtime dependencies.**

## Releasing (maintainers)

1. Update `lib/mailermine/version.rb` and move *Unreleased* in `CHANGELOG.md` to the new
   version.
2. Merge to `main`, tag `v1.4.0`, then `gem build mailermine.gemspec && gem push mailermine-1.4.0.gem`
   (MFA required).
