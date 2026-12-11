## ADDED Requirements

### Requirement: Adapter contract

Every provider kind SHALL be served by an adapter conforming to
`QuotaProviding`, exposing a stable identifier, a display name, a symbol and an
asynchronous `snapshot()` operation that MUST NOT throw.

#### Scenario: Failure is data

- **WHEN** an adapter cannot read its source
- **THEN** `snapshot()` returns an unavailability reason and does not throw

### Requirement: Acquisition taxonomy

Every provider entry SHALL declare exactly one acquisition strategy among
`api`, `cli`, `local-log`, `web-session` and `manual`. An adapter SHALL implement only
the strategies it can honour and MUST return an actionable reason for the
others.

#### Scenario: Unsupported strategy

- **WHEN** an entry declares `web-session` and its adapter does not implement it
- **THEN** the adapter reports that the strategy is not implemented and names the strategy it expects

### Requirement: Ambient credential sourcing

Adapters SHALL read an existing credential from a documented local source and
MUST NOT prompt for, collect or store one.

| Provider | Source |
|---|---|
| Claude Teams | `~/.claude/.credentials.json`, key `claudeAiOauth.accessToken` |
| Google AI | `~/.gemini/oauth_creds.json`, key `access_token` |
| Ollama Cloud | `OLLAMA_API_KEY` when set, otherwise the device key `~/.ollama/id_ed25519` |

#### Scenario: Credential file missing

- **WHEN** `~/.claude/.credentials.json` does not exist
- **THEN** the Claude adapter reports an actionable reason naming the file and the command that recreates it

#### Scenario: Environment variable missing but device key present

- **WHEN** `OLLAMA_API_KEY` is unset and `~/.ollama/id_ed25519` exists
- **THEN** the Ollama adapter signs the request with the device key instead of failing

#### Scenario: No Ollama credential at all

- **WHEN** `OLLAMA_API_KEY` is unset and `~/.ollama/id_ed25519` does not exist
- **THEN** the Ollama adapter reports both paths and the `ollama signin` command

### Requirement: Credential confidentiality

A credential SHALL NOT be copied, persisted, logged, displayed, or included in
an error message, a notification or a history sample.

#### Scenario: Error text is secret-free

- **WHEN** a request fails with an authentication error
- **THEN** the reported reason names the credential source, never its value

### Requirement: Fixed endpoint hosts

Each adapter SHALL target a fixed endpoint host compiled into the adapter. The
configuration MUST NOT allow overriding the host of an authenticated request.

#### Scenario: No configurable base URL

- **WHEN** a provider entry declares an arbitrary `endpoint`
- **THEN** the adapter ignores its host for authenticated calls, or rejects the value, so a token cannot be sent to a user-chosen host

### Requirement: Claude Teams acquisition

The Claude adapter SHALL call `GET https://api.anthropic.com/api/oauth/usage`
with the ambient OAuth token, the `anthropic-beta: oauth-2025-04-20` header and
a Claude Code user agent. It SHALL map the response to windows labelled for the
5-hour and weekly allowances, with `limit: 100`, `unit: "%"`, `used` equal to
the reported utilization percentage and `resetsAt` equal to the reported reset
instant.

#### Scenario: Both windows reported

- **WHEN** the response reports a 5-hour utilization of `18` and a weekly utilization of `55`
- **THEN** the adapter emits two windows, `5h` at `82%` remaining and `weekly` at `45%` remaining

#### Scenario: Model-scoped weekly window

- **WHEN** the response carries a scoped weekly limit for one model
- **THEN** that limit is emitted as its own window, labelled with the model display name

#### Scenario: Expired token

- **WHEN** the OAuth token is expired
- **THEN** the adapter reports that the user must run `claude` to refresh it, and does not attempt a refresh flow

### Requirement: Google AI acquisition

The Google adapter SHALL call the Gemini CLI quota endpoint
`POST https://cloudcode-pa.googleapis.com/v1internal:retrieveUserQuota` with
the ambient OAuth token and the resolved project identifier.

When `acquisition.type` is `cli`, the adapter SHALL run `agy usage --json` and
map every bucket's `remaining_fraction` to a window. It SHALL map each
returned quota bucket to a window whose `used` is `(1 − remainingFraction) × 100`,
`limit` is `100`, `unit` is `"%"`, and `resetsAt` is the bucket reset instant.

#### Scenario: Bucket mapped to a window

- **WHEN** a bucket reports `remainingFraction: 0.40` and a reset instant
- **THEN** the adapter emits a window at `60%` used with that reset instant

#### Scenario: `agy usage` mapped

- **WHEN** `agy usage --json` returns a bucket with `id: "gemini-weekly"` and `remaining_fraction: 0.72`
- **THEN** the adapter emits a window at `28%` used with that identifier and the bucket reset instant

#### Scenario: `agy` missing

- **WHEN** the `agy` binary is not found
- **THEN** the adapter reports that `agy` is missing and suggests `agy login`

#### Scenario: No project identifier

- **WHEN** no project can be resolved from local configuration or `GOOGLE_CLOUD_PROJECT`
- **THEN** the adapter reports the missing project and performs no request

### Requirement: Ollama Cloud acquisition

The Ollama adapter SHALL call `GET https://ollama.com/api/balance`,
authenticated as described in the credential requirements. It SHALL support
both documented response shapes: legacy session and weekly allowances, and
credit-based balances.

#### Scenario: Legacy allowances

- **WHEN** the response reports `included.session.remaining_percent: 88` and `included.weekly.remaining_percent: 45`
- **THEN** the adapter emits a session window at `88%` remaining and a weekly window at `45%` remaining

#### Scenario: Credit-based plan

- **WHEN** the response reports `included.balance_usd` and `included.allowance_usd`
- **THEN** the adapter emits one window with `unit: "USD"`, `limit` equal to the allowance and `used` equal to allowance minus balance, with the period end as reset instant

### Requirement: Ollama device-key signing

When `OLLAMA_API_KEY` is absent, the Ollama adapter SHALL sign each request with
the device key at `~/.ollama/id_ed25519`.

- Parse the unencrypted OpenSSH `openssh-key-v1` Ed25519 key. An encrypted key
  or a non-Ed25519 algorithm SHALL yield an actionable reason.
- Append `ts`, equal to the current Unix time in seconds, to the query string.
- Sign the UTF-8 bytes of `<METHOD>,<request URI>`, the URI including the `ts`
  parameter.
- Build an SSH signature blob containing the `ssh-ed25519` algorithm name, the
  32-byte public key and the 64-byte signature, each length-prefixed.
- Send `Authorization: <base64 public key blob>:<base64 signature blob>`, with
  no `Bearer` prefix.

#### Scenario: Signed request shape

- **WHEN** the adapter issues `GET https://ollama.com/api/balance` without an API key
- **THEN** the query carries `ts`, the signed bytes are `GET,/api/balance?ts=…`, and the header is `<public key>:<signature>` without `Bearer`

#### Scenario: Encrypted device key

- **WHEN** `~/.ollama/id_ed25519` is passphrase-protected or uses another algorithm
- **THEN** the adapter reports that an unencrypted Ed25519 key is required and suggests `ollama signin`

### Requirement: Manual acquisition

An adapter configured with `manual` SHALL return the windows declared in
`manualWindows`. When that array is absent or empty, it SHALL return an
actionable reason naming `manualWindows`.

#### Scenario: Empty manual configuration

- **WHEN** an entry declares `manual` with no windows
- **THEN** the card explains that `manualWindows` must be added to the configuration

### Requirement: Failure isolation and last-good snapshot

Providers SHALL be refreshed concurrently, and one adapter failing MUST NOT
prevent the others from being displayed. When a refresh fails after a previous
success, the store SHALL retain the last successful snapshot and surface the
failure as a separate, non-blocking notice carrying its instant.

#### Scenario: One provider down

- **WHEN** two providers succeed and one fails during the same refresh
- **THEN** all three remain visible, the two with fresh values and the third with its last good snapshot and a failure notice

#### Scenario: First refresh fails

- **WHEN** a provider fails before it has ever succeeded
- **THEN** its card shows the unavailability reason and no quota values

### Requirement: Rate-limit compliance

Adapters SHALL respect the documented request cadence of their endpoint and
MUST honour a `Retry-After` response. After a rate-limit response, the adapter
SHALL back off and report the condition without discarding the last good
snapshot.

#### Scenario: Retry-After honoured

- **WHEN** the endpoint answers `429` with `Retry-After: 120`
- **THEN** no new request is issued to that endpoint for at least 120 seconds

#### Scenario: Claude polling floor

- **WHEN** the scheduled refresh interval is shorter than 60 seconds
- **THEN** the Claude adapter is still queried at most once every 60 seconds

### Requirement: Honesty rule

An adapter MUST NOT return a quota value it did not obtain from its source.
Unknown values SHALL be omitted, never replaced by zero or a placeholder.

#### Scenario: Unparseable response

- **WHEN** the endpoint returns a payload that does not match the expected shape
- **THEN** the adapter reports an unavailability reason and emits no windows
