# Design — add-quotaful-v1

Decisions settled with the user at the proposal gate. Each one is normative
for the capability specs.

## D1 — Multi mode is a list of icon slots

The multi presentation is not "one icon per provider". It is an ordered list of
icon **slots**, each targeting either a provider or a single window of a
provider.

```json
"icons": [
  { "target": "provider", "provider": "claude-teams" },
  { "target": "provider", "provider": "ollama-cloud" },
  { "target": "window", "provider": "claude-teams", "window": "weekly" }
]
```

Rationale: it is the literal reading of "configurable icons", it covers both
granularities without a later model change, and the cost is one referenced
target in the model — not UI complexity.

Consequences:

- A slot referencing a missing provider or window MUST be rejected at
  configuration time with a named error, not silently skipped.
- Slot order is the menu bar order.
- A provider with no slot still appears in the popover.

## D2 — Focus shows the mean of the remaining fractions

The focused icon keeps a neutral glyph and displays the arithmetic mean of the
remaining fractions across every window of every enabled provider.

- `mean = (Σ remaining_i / limit_i) / n`, over the windows whose fraction is
  known.
- `18 %`, `24 %` and `55 %` give `97 / 300 = 32.3 %` — the reference
  computation given by the user.
- Windows whose limit is unknown are excluded from both the sum and the count.
- When no fraction is known, the icon renders the glyph alone.
- Aggregation is per window, not per provider.
- One window = one voice: no weighting by limit amount, because limit
  magnitudes are not comparable across units.

Trade-off accepted: a single exhausted window can be masked by the average.
The per-window alerts from D3 are the mitigation — the alert fires on the
exhausted window even when the aggregate looks healthy.


## D3 — Low-quota alerts are in v1, anti-spam

A new `low-quota-alerts` capability is part of v1.

- Alert when a window's remaining fraction crosses its threshold **downwards**.
- Emit exactly one notification per crossing. The alert re-arms only after the
  window rises back above its threshold (refresh brings it back, or the window
  resets).
- Threshold is per window, configurable, default `0.20`.
- The notification names the provider, the window, the remaining percentage and
  the threshold.
- Notification authorisation is requested on first need; refusing it MUST
  leave every other feature working.
- No alert on application launch for a window already below threshold without
  a new crossing — launch restores state, it does not fire.

## D4 — French and English UI from v1

The application UI ships in French and English. The repository stays English.

- Every user-visible string goes through an in-module localisation table
  (`L10n`) offering French and English. String Catalogs are not usable here:
  they need Xcode's `xcstringstool`, and the project builds with Command Line
  Tools only. No string literal is rendered directly in a view.
- The active language follows the system language, falling back to English.
- Number, percentage and date formatting use the user's locale.
- Provider-authored reasons returned by adapters are data, not UI copy: they
  are surfaced verbatim in the locale of the adapter author (English in v1).
- No in-app language switch in v1; it is a system setting.

## D5 — Apache-2.0

The project is licensed under Apache-2.0.

- `LICENSE` holds the full Apache-2.0 text at the repository root.
- `NOTICE` records the copyright holder and the project name.
- Source files carry `// SPDX-License-Identifier: Apache-2.0`.
- Contributions are accepted under the same licence; no CLA in v1.
- README states the licence and links to `LICENSE`.

## D6 — Distribution through a Homebrew cask

- Every tagged release publishes a versioned `.app` bundle as a GitHub Release
  asset, ad-hoc signed (`codesign --sign -`).
- A Homebrew cask installs it (`brew install --cask quotaful`), backed by a
  project tap in v1.
- No Apple Developer account and no notarisation in v1. Homebrew removes the
  quarantine attribute, so the ad-hoc signed bundle launches without a
  Gatekeeper block; the README states this explicitly.
- CI builds the bundle on tag and updates the cask.
- Versioning follows semantic versioning.

## D7 — Configuration lives in Application Support

- Path: `~/Library/Application Support/Quotaful/config.json`, UTF-8.
- Created with default content on first launch when absent.
- The path is obscure, so the application MUST offer an **Open configuration**
  action that creates the file if missing and reveals it to the user.
- Decoding stays lenient: only `id` and `kind` are required per provider; every
  other field defaults.
- Because the location is macOS-conventional rather than CLI-friendly, the
  README and the popover both name the path explicitly.

## D8 — Persistent quota history is in v1

A `quota-history` capability is part of v1, despite its cost.

- Each refresh records a sample per window: timestamp, used, limit, unit.
- Identical consecutive samples are collapsed to avoid writing noise.
- History is stored under `~/Library/Application Support/Quotaful/`.
- The popover renders a per-window trend over a selectable range.
- A retention policy bounds the store; the concrete format (append-only file
  or embedded database), the retention window and the schema-migration rule
  are decided in the `quota-history` spec, not here.
- No synchronisation and no export in v1.
- A corrupt or unreadable history MUST NOT prevent the app from displaying
  live quota; the store degrades, the gauge does not.

## D9 — Ambient credentials, read-only

The three v1 sources require a credential, so the promise narrows from "no
credentials" to "no credential collection or storage".

- Sources, read in place for the duration of a request:
  - Claude Teams → `~/.claude/.credentials.json` (`claudeAiOauth.accessToken`),
    with a macOS Keychain fallback allowed later.
  - Google AI → `~/.gemini/oauth_creds.json` (`access_token`).
  - Ollama Cloud → `OLLAMA_API_KEY` from the environment.
- A token is never copied, persisted, logged, displayed, or included in an
  error, a notification or a history sample.
- Endpoint hosts are fixed inside each adapter. No user-supplied base URL in
  v1: a configurable endpoint plus a bearer token is a token-exfiltration
  primitive.
- An expired or missing token yields an actionable reason ("run `claude` /
  `gemini` to refresh", "export OLLAMA_API_KEY"). No token-refresh flow in v1.
- The README states this access explicitly; it is a deliberate, disclosed
  trade-off, not a hidden behaviour.

## D10 — Ollama dual authentication

Ollama Cloud accepts two ambient modes in v1.

1. `OLLAMA_API_KEY` present → `Authorization: Bearer <key>`.
2. Otherwise, sign the request with the device key at `~/.ollama/id_ed25519`.

The device-key scheme, taken from Ollama's client source (`server/cloud_proxy.go`,
`auth/auth.go`):

- Append `ts` = Unix seconds to the query string.
- Sign the UTF-8 bytes of `<METHOD>,<request URI>`, where the URI already
  contains the `ts` parameter.
- Build an SSH signature blob: length-prefixed `ssh-ed25519`, length-prefixed
  32-byte public key, length-prefixed 64-byte signature.
- Send `Authorization: <base64(public key blob)>:<base64(signature blob)>`,
  with no `Bearer` prefix.

Constraints:

- The key file is an unencrypted OpenSSH `openssh-key-v1` Ed25519 key.
  CryptoKit performs the signature; parsing the OpenSSH container and encoding
  the SSH blob are implemented in the project. An encrypted key or a different
  algorithm yields an actionable reason.
- The scheme is client-source-derived, not documented by Ollama. A server
  change can break it silently; the API-key path stays the documented fallback.
- Implementation is not complete until an end-to-end `/api/balance` call with
  the device key is verified against the live service.

## Architecture

### Shape

One SwiftPM executable target, SwiftUI `MenuBarExtra`, macOS 13+, no
third-party package. Layers, from the outside in:

- **Presentation** — status label (focus / text / multi), popover, localisation.
- **Store** — single-flight refresh, last-good snapshots, notices.
- **Providers** — `QuotaProviding` adapters, registry, ambient credential readers.
- **Domain** — quota model, fraction computation, focus aggregation.
- **Persistence** — configuration, history, alert state.

### Runtime flow

1. Configuration is decoded and passed to the registry, which builds one
   adapter per enabled provider.
2. A refresh runs one task group over all enabled adapters; each adapter
   resolves its credential, calls its fixed endpoint and maps the payload to
   windows.
3. The store publishes a complete snapshot set, retains last-good snapshots on
   failure and raises notices.
4. The domain computes each fraction and the focus aggregate.
5. Presentation renders the status item and, on demand, the popover.
6. Successful samples feed the history store; fraction transitions feed the
   alert engine.

### Concurrency

`AppStore` is `@MainActor`; the refresh is single-flight. Adapters are
`Sendable` and `async`, and run in a task group. No adapter touches UI state.
The Swift 5 language mode is pinned at the target level; migrating to Swift 6
mode is a separate change.

### Files owned by the application

| Path | Content |
|---|---|
| `~/Library/Application Support/Quotaful/config.json` | user configuration |
| `~/Library/Application Support/Quotaful/history/YYYY-MM-DD.jsonl` | samples |
| `~/Library/Application Support/Quotaful/alert-state.json` | armed/disarmed state |

## Alternatives considered

| Decision | Alternative | Why rejected |
|---|---|---|
| SwiftUI `MenuBarExtra` | Tauri, Electron | Bundle size and tray fidelity; a gauge does not justify a web runtime |
| One status item | N `MenuBarExtra` scenes | N timers and N popovers; chips in one label cover the requirement |
| JSONL history | SQLite | Adds a system-library target for a workload that is append-only and small |
| OAuth usage endpoint (Claude) | local JSONL transcripts | Transcripts give token counts, not the plan window |
| Gemini CLI quota endpoint | AI Studio API key | No public AI Studio usage endpoint exists |
| Mean of fractions | limit-weighted total | Weights are not comparable across units |
| Ambient credentials | stored keys | Storage is what we refuse; reading an existing session is disclosed |

## Risks

| Risk | Impact | Mitigation |
|---|---|---|
| Claude usage endpoint is undocumented and rate-limited | Silent breakage, 429 bursts | Fixed 60 s floor, `Retry-After`, last-good snapshot, actionable reason |
| Ollama device-key scheme comes from client source | Silent breakage | API key fallback, end-to-end verification gate, README disclosure |
| Gemini project cannot be resolved | Google provider unusable | Actionable reason naming `GOOGLE_CLOUD_PROJECT` |
| OpenSSH key parsing is ours | Signing bugs | Unit tests against a generated key; encrypted key refused explicitly |
| Menu bar overflow with many slots | Unreadable chips | Bounded chip content; multi mode is opt-in |
| Notification authorisation refused | No alerts | Feature inert, visible state, everything else works |
| No notarisation | Gatekeeper friction on manual install | Homebrew strips quarantine; documented manual step |
| Swift 5 mode hides concurrency bugs | Data races | Single-flight, `@MainActor` state, adapters without shared state |

## D11 — A settings window, not Finder

The popover opens a SwiftUI `Window` scene instead of revealing the
configuration file.

- A true sheet cannot be anchored to the menu bar popover: the popover closes
  as soon as it loses focus, which would destroy the sheet. An
  application-modal session would block the main actor and freeze refresh.
- The window is centered and the application is activated, so it behaves as
  the only window of an otherwise windowless app.
- The form covers the common settings. A *Reveal configuration file* action
  remains for manual windows and advanced fields.
- Save validates and re-decodes the draft through the same decoder as launch;
  a failure names the JSON path and writes nothing.

## D12 — Display basis: remaining or used

A global `displayBasis` field selects what the whole application shows.

- `remaining` (default) or `used`; invalid values fail decoding.
- Used fraction = `used / limit`, clamped, unknown when the limit is not
  positive or the window is pending reset.
- The aggregate is the mean over the same known windows; the mean of used
  fractions equals `1 − mean(remaining)` for the same set.
- Colour coding and alert thresholds stay keyed to the **remaining** fraction:
  a user who displays used quota must still see danger.
- History charts will follow the same basis when implemented.

## D13 — Brand marks, colour and template

- Provider cards use the colour SVG; menu bar chips use the monochrome SVG as a
  template image, so macOS tints it for light and dark menu bars.
- Marks are copied into `Contents/Resources/Icons/<brand>/` by the Makefile
  rather than through a SwiftPM resource bundle, so `swift run` keeps working
  and falls back to the configured SF Symbol.
- Sources and trademark attribution live in `assets/icons/NOTICE.md`.
- The Google AI provider carries the Antigravity mark: the quota source is the
  Gemini CLI / Code Assist endpoint that Antigravity also uses. If Antigravity
  becomes a distinct provider kind, it gets its own entry.

## D14 — Guided CLI authentication

- The settings window reports each provider's credential source and offers a
  connect action.
- The connect action runs the provider's official login command in Terminal:
  `claude`, `gemini`, `ollama signin`. The command is a fixed string from an
  enum; nothing the user types is interpolated into the script.
- Reimplementing the providers' OAuth flows in-app was rejected: Claude's flow
  is undocumented and bound to Anthropic's client id; Google's belongs to the
  Gemini CLI client. Both carry terms-of-service and stability risks.
- Ollama has no OAuth2; it keeps API key (session or Keychain) and device key.
- The only stored secret is an Ollama API key the user explicitly asks to
  remember, in the macOS Keychain. Every other credential stays in place.

## D15 — Google quota from `agy usage`

- The Antigravity CLI exposes `agy usage --json`: groups of buckets with `id`,
  `name`, `window`, `remaining_fraction` and `reset_time`.
- Google's default acquisition becomes `cli`, replacing the OAuth endpoint and
  project resolution. The OAuth `api` path remains available, not default.
- The binary and arguments are fixed (`agy`, `usage`, `--json`) and resolved
  through the user's login shell.
- The login command becomes `agy login`.

## Migration

No prior version and no stored data exist. The configuration, history and alert
state are all created on first launch; no migration path is required.










