## 1. Foundations

- [x] 1.1 Create the SwiftPM package, macOS 13 platform floor, `Quotaful` executable target, Swift 5 language mode
- [x] 1.2 Add `Resources/Info.plist` with `LSUIElement`, bundle identifier and version keys
- [x] 1.3 Add the `Makefile` targets `build`, `bundle`, `run`, `install`, `open-config`, `clean`
- [x] 1.4 Add `.gitignore`, `LICENSE` (Apache-2.0), `NOTICE` and SPDX headers to every source file
- [x] 1.5 Add the CI workflow: release build, tests, `openspec validate --all --strict` on `macos-latest`
- [x] 1.6 Add `SECURITY.md` with a private reporting channel
- [x] 1.7 Add `CHANGELOG.md` with the initial unreleased section

## 2. Domain and configuration

- [x] 2.1 Implement `QuotaWindow`, `ProviderSnapshot` and the remaining-fraction rules, including the unknown-limit and pending-reset cases
- [x] 2.2 Implement the focus aggregation as the mean of known fractions, excluding unknown windows from sum and count
- [x] 2.3 Implement `AppConfig`, `ProviderConfig`, `ProviderKind`, `DisplayMode` and `AcquisitionStrategy` with lenient decoding and documented defaults
- [x] 2.4 Implement icon slots with provider and window targets, order preservation, and validation of unknown or disabled providers
- [x] 2.5 Implement alert-threshold resolution: window override, provider default, application default
- [x] 2.6 Implement `ConfigStore` at `~/Library/Application Support/Quotaful/config.json`, creation on first launch, never overwrite
- [x] 2.7 Surface decoding errors with their JSON path, keeping the last valid configuration
- [x] 2.8 Implement the reload action and the open-configuration action
- [x] 2.9 Write decoder tests: minimal entry, empty object, unknown keys, duplicate id, unknown kind, invalid mode, clamped interval, out-of-range threshold, malformed JSON

- [x] 2.10 Add a settings window scene opened from the popover
- [x] 2.11 Edit display mode and refresh cadence in the settings window
- [x] 2.12 Edit provider enabled flag, display name, acquisition type and threshold
- [x] 2.13 Edit icon slots: add, remove, reorder, target provider or window
- [x] 2.14 Validate on save, refuse incoherent configurations and show the JSON path

- [x] 2.16 Report each provider's authentication source in the settings window
- [x] 2.17 Add a connect action that launches the official CLI login in Terminal
- [x] 2.18 Resolve Ollama credentials as session key, stored key, environment, device key
- [x] 2.19 Store an Ollama API key in the Keychain only on explicit request
- [x] 2.20 Refresh providers after a credential change without restarting
- [x] 2.21 Make status queries metadata-only so opening settings never prompts
- [x] 2.22 Cache the Claude token and the stored Ollama key in memory
- [x] 2.23 Read the stored Ollama key silently from the login keychain
- [x] 2.24 Mirror the Claude token in Quotaful's own keychain item

## 3. Provider adapters

- [x] 3.1 Define the `QuotaProviding` contract and the registry, including refusal of unimplemented strategies
- [x] 3.2 Implement the ambient credential readers: Claude OAuth file, Gemini OAuth file, `OLLAMA_API_KEY`
- [x] 3.3 Enforce fixed endpoint hosts and assert that no configured value can redirect an authenticated request
- [x] 3.4 Assert credential confidentiality: no token in logs, errors, notices or samples
- [x] 3.5 Implement the Claude adapter: request shape, headers, mapping of 5-hour and weekly windows, model-scoped windows, expired-token reason
- [x] 3.6 Implement the Google adapter: project resolution, request shape, bucket mapping, missing-project reason
- [x] 3.7 Implement the Ollama adapter: bearer mode, session and weekly shapes, credit shape, both response variants
- [x] 3.8 (removed) Device-key signing for `balance`: rejected by the live endpoint with 401; the primitive and its tests were deleted
- [x] 3.10 Implement the manual acquisition path and its empty-configuration reason
- [x] 3.11 Implement concurrent refresh with failure isolation and last-good snapshot retention
- [x] 3.12 Implement rate-limit handling: 60 s Claude floor, `Retry-After`, backoff without discarding last good values
- [x] 3.13 Write adapter tests with recorded fixtures: mapping, malformed payload, expired token, missing credential, 429
- [x] 3.14 Serve Google quota from `agy usage --json` and make `cli` its default acquisition
- [x] 3.15 Require an API key for the Ollama balance and link the keys page

## 4. Presentation

- [x] 4.1 Implement the accessory application with a single status item, no Dock icon and no window
- [x] 4.2 Implement focus mode: glyph and rounded aggregate, glyph alone when unknown
- [x] 4.3 Implement text mode with the localised `left` suffix
- [x] 4.4 Implement multi mode: one chip per slot, provider mean or window fraction, unknown marker, fallback glyph
- [x] 4.5 Implement the popover shell: header, provider cards, footer actions, 320–400 pt width
- [x] 4.6 Implement provider cards: window rows, remaining/limit/unit, percentages, reset instants
- [x] 4.7 Implement non-blocking notices: configuration error, stale snapshot with instant, empty state
- [x] 4.8 Implement the colour palette for bars and percentages, never for the menu bar label
- [x] 4.9 Implement accessibility labels for the status item and every provider card
- [x] 4.10 Add the French and English String Catalog and locale-aware number and date formatting
- [x] 4.11 Disable the refresh action while a refresh is in flight, keeping previous values visible

- [x] 4.16 Render quotas as pie gauges with a grey background
- [x] 4.17 Add the optional inner 5-hour sector, default on
- [x] 4.18 Apply the 10/25% colour thresholds with green or blue by basis
- [x] 4.19 Show extra windows as at most two tooltips with a distinct colour
- [x] 4.20 Lay out the extended card as mark plus three groups
- [x] 4.21 Use the most comfortable value in focus: max remaining, min used

## 5. Alerts

- [ ] 5.1 Implement the crossing state machine: strict downward crossing, equality does not fire, one alert per crossing
- [ ] 5.2 Implement re-arming after recovery or reset
- [ ] 5.3 Implement state restoration at launch, reload and provider re-enable without firing
- [ ] 5.4 Persist armed/disarmed state in `alert-state.json`, keyed by provider and window
- [ ] 5.5 Implement notification content and localisation, with no credential or payload
- [ ] 5.6 Implement one notification per refresh cycle with grouping of simultaneous crossings
- [ ] 5.7 Request authorisation on first need only; degrade cleanly when refused and expose the system settings path
- [ ] 5.8 Ensure failed or stale refreshes never trigger or suppress a crossing
- [ ] 5.9 Implement notification activation opening the popover on the concerned provider

## 6. History

- [ ] 6.1 Implement the JSONL store: one append-only file per UTC day, versioned schema, exact sample shape
- [ ] 6.2 Implement sampling after successful refreshes only, collapsing identical consecutive samples
- [ ] 6.3 Implement 30-day retention pruning at launch and at most once per day
- [ ] 6.4 Implement the 6 h / 24 h / 7 d ranges, 24 h default, applied to every chart
- [ ] 6.5 Implement hourly downsampling above 400 points, without inventing points
- [ ] 6.6 Implement per-window trend rendering with gaps for missing samples and a no-history state
- [ ] 6.7 Implement unknown-version and malformed-line tolerance
- [ ] 6.8 Implement write-failure handling: history disabled notice, gauge unaffected, refresh not blocked
- [ ] 6.9 Implement the clear-history action with confirmation
- [ ] 6.10 Assert no network access in the history path

## 7. Delivery

- [ ] 7.1 Write the README: tagline, badges, why, mode mockups, provider matrix, install, configuration, credential disclosure, architecture, roadmap, contributing, licence
- [ ] 7.2 Write `AGENTS.md`: purpose, non-goals, golden rules, repository map, invariants, OpenSpec workflow, commands, provider procedure, conventions, definition of done, agent boundaries
- [ ] 7.3 Add the release workflow: tag `vX.Y.Z`, bundle, checksum, GitHub Release asset, cask update
- [ ] 7.4 Create the Homebrew tap and the cask, documenting the Gatekeeper behaviour for manual installs
- [ ] 7.5 Document the source build with Command Line Tools only
- [ ] 7.6 Add gitmoji commit convention to `AGENTS.md` and keep `CHANGELOG.md` current
- [ ] 7.7 Credit the brand icon sources and trademarks in `assets/icons/NOTICE.md` and the README

## 8. Verification

- [ ] 8.1 `swift build -c release` clean
- [x] 8.2 `swift run QuotafulChecks` green, covering the decoder, the model, the adapters and the alert state machine (XCTest is unavailable with Command Line Tools only)
- [ ] 8.3 `openspec validate --all --strict` green
- [ ] 8.4 End-to-end read verified against Claude, Google and Ollama with real ambient credentials
- [ ] 8.5 Device-key signing verified against the live `/api/balance` endpoint
- [ ] 8.6 Manual verification of the three display modes, the popover, notices, alerts and history
- [ ] 8.7 Manual verification that a refused notification authorisation leaves every other feature working
- [ ] 8.8 Archive the change and confirm the main specs reflect all seven capabilities
