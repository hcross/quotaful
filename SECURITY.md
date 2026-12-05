# Security Policy

## Reporting a vulnerability

Report security issues privately through GitHub Security Advisories on
`hcross/quotaful`. Do not open a public issue.

Please include the affected version, a description of the impact, and the
smallest reproduction you can share. Never include a real credential, token or
personal quota export in a report, an issue or a pull request: redact it.

## Scope

Quotaful reads ambient credentials owned by other tools (the Claude OAuth file,
the Gemini CLI OAuth file, `OLLAMA_API_KEY` and `~/.ollama/id_ed25519`) to call
fixed provider endpoints. A report is in scope when it shows that a credential
can reach a host other than its provider, that a credential can be written to
disk, a log, a notification or a history sample, or that a crafted
configuration can redirect an authenticated request.

## Supported versions

The latest released minor version receives security fixes.
