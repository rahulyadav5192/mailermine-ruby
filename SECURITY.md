# Security policy

## Reporting a vulnerability

**Please don't report security issues in public issues, discussions or pull requests.**

Report them privately:

- Email [security@mailermine.com](mailto:security@mailermine.com), or
- use **Report a vulnerability** on this repository's
  [Security tab](https://github.com/rahulyadav5192/mailermine-ruby/security/advisories/new).

Include the affected version, a description of the impact, and steps to reproduce. We
acknowledge reports within 3 business days and send an assessment within 7.

## Supported versions

Security fixes go into the latest minor release.

## Handling API keys and webhook secrets

- Never commit API keys or webhook signing secrets. Use environment variables, Rails
  credentials or a secret manager.
- Give each app a key with only the scopes it needs (see
  [docs/api-keys.md](docs/api-keys.md)), and rotate keys you suspect were exposed.
- Always verify webhook signatures (see [docs/webhooks.md](docs/webhooks.md)).
- The gem never logs requests. If you add logging around it, don't log the
  `Authorization` header.
