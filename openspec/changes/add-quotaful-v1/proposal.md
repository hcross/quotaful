## Why

A developer holding several inference subscriptions (Google AI, Claude Teams,
Ollama Cloud) has no single place to see what remains. Each provider has its
own console and reset schedule, so exhaustion is discovered when a request
fails — mid-task. The macOS menu bar is the lowest-latency surface for a
glanceable gauge, and no existing tool covers these providers behind a
user-extensible configuration model.

## What Changes

- Introduce **Quotaful**, a native macOS 13+ menu bar application built with
  SwiftUI and no third-party runtime dependency.
- Model quota as **provider → windows**, where a window is a bounded allowance
  with a label, used amount, limit, unit and optional reset time, so one
  provider can expose several allowances (e.g. 5-hour and weekly).
- Render quota in the menu bar in two user-selected modes:
  - `focus`: a single compact icon, width-bounded to a configurable target
    (≈30 mm), showing the worst remaining allowance.
  - `multi`: one independently configurable icon per provider, each with its
    own glyph and ordering.
- Open a detail popover when an icon is clicked: every enabled provider, every
  window, remaining amount and percentage, reset time, last refresh.
- Make providers **fully configurable**: an arbitrary number of provider
  instances, each with kind, display name, glyph, enabled flag, position and
  acquisition settings — no recompilation to add an instance.
- Define a provider adapter contract with a **declared acquisition strategy**:
  `api`, `local-log`, `web-session` or `manual`. Ship adapters for the three
  initial providers; where no reliable source exists, the adapter reports an
  actionable reason and never fabricates a value.
- Define refresh behaviour: scheduled refresh, manual refresh, visible
  last-refresh timestamp.
- Emit **low-quota alerts** through Notification Centre: one notification per
  window per downward threshold crossing, re-armed only when the window rises
  back above its threshold. Threshold is configurable per window, default 20%.
- Persist **per-window quota history** locally and render a trend chart in the
  popover, under a defined retention policy.
- Read each provider's **existing local credential** read-only (Claude OAuth
  file, Gemini CLI OAuth file, `OLLAMA_API_KEY`, or the Ollama device key at
  `~/.ollama/id_ed25519`) to call its usage endpoint. Tokens and keys are never
  copied, stored or displayed.
- Deliver the project as an open-source repository: README, AGENTS.md,
  CI, gitmoji history, license, reproducible local build.
- **Explicitly excluded from v1**: credential *collection or storage*, scraping
  authenticated provider consoles with user passwords, telemetry, hosted
  backend, iOS/Windows/Linux.

## Capabilities

### New Capabilities

- `quota-model`: allowance and window model, remaining fraction semantics,
  reset times, and the aggregation rule used by the focused icon.
- `provider-configuration`: the user-editable configuration — provider
  instances, per-icon presentation, refresh cadence, validation and error
  reporting.
- `provider-integrations`: the adapter contract, the acquisition taxonomy, and
  the three initial providers with honest unavailability behaviour.
- `menu-bar-presentation`: focus and multi rendering, icon configuration,
  click-to-open details, and the app's resident behaviour.
- `low-quota-alerts`: threshold crossing detection, one-shot notification
  semantics, re-arming, and behaviour when notification authorisation is
  refused.
- `quota-history`: local persistence of window samples, sampling rules,
  retention, schema versioning and the trend chart.
- `project-delivery`: open-source packaging — build, CI, documentation
  contract, license and distribution path.

### Modified Capabilities

_None — this is the initial capability set._

## Impact

- **New code**: SwiftPM package with an executable target and an app bundle
  definition; macOS 13+ floor; Command Line Tools sufficient to build.
- **User filesystem**: a configuration directory and file under the user's
  home — exact location to confirm (see open questions).
- **Network**: only through adapters whose declared strategy requires it. The
  first implementation slice performs no network access.
- **Security**: no credential is collected, stored or displayed. Existing
  ambient tokens are read in place for the duration of a request, and endpoint
  hosts are fixed inside each adapter.
- **Permissions**: notification authorisation is requested on first need. A
  refusal MUST leave every other feature functional.
- **Local storage**: quota history is written under
  `~/Library/Application Support/Quotaful/`, bounded by a retention policy.
- **Repository**: public on GitHub, English content, gitmoji commits,
  OpenSpec as the source of truth.

## Open Questions

These must be settled before the capability specs are written. Each one
changes at least one requirement.

1. **Multi-mode granularity** — one icon per provider, or one icon per quota
   window?
2. **Focus-mode aggregation** — worst remaining percentage across providers,
   or a weighted total?
3. **Notifications** — low-quota alerts via macOS Notification Centre in v1,
   or deferred?
4. **UI language** — English only, or localisation (French) in v1?
5. **License** — MIT or Apache-2.0?
6. **Distribution** — source build only, Homebrew cask, or notarised DMG in v1?
7. **Configuration location** — `~/.config/quotaful/` or
   `~/Library/Application Support/Quotaful/`?
8. **History** — per-window history and sparklines in v1, or explicitly
   deferred?
