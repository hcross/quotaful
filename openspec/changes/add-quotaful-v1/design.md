# Design — add-quotaful-v1

Decisions settled with the user at the proposal gate. Each one is normative
for the capability specs.

## D1 — Multi mode is a list of icon slots

The multi presentation is not "one icon per provider". It is an ordered list of
icon **slots**, each targeting either a provider or a single window of a
provider.

```json
"icons": [
  { "target": "provider", "id": "claude-teams" },
  { "target": "provider", "id": "ollama-cloud" },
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

- Every user-visible string goes through the macOS localisation mechanism
  (String Catalog); no string literal is rendered directly in a view.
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







