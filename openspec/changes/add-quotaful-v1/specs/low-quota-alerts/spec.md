## ADDED Requirements

### Requirement: Threshold resolution

A window's alert threshold SHALL resolve in this order: the window's own
`alertThreshold` when declared, otherwise its provider's `alertThreshold`,
otherwise the application default `0.20`.

#### Scenario: Window overrides provider

- **WHEN** a provider declares `0.20` and one of its manual windows declares `0.05`
- **THEN** that window alerts at 5% and the provider's other windows at 20%

#### Scenario: Default applies

- **WHEN** neither the window nor the provider declares a threshold
- **THEN** the window alerts at `0.20`

### Requirement: Downward crossing detection

An alert SHALL fire only when a window's remaining fraction moves from a value
greater than or equal to its threshold to a value strictly below it. Equality
SHALL NOT fire.

#### Scenario: Crossing fires

- **WHEN** a window goes from `0.24` to `0.18` with a threshold of `0.20`
- **THEN** an alert fires

#### Scenario: Equality does not fire

- **WHEN** a window moves to exactly `0.20` with a threshold of `0.20`
- **THEN** no alert fires

#### Scenario: First observation

- **WHEN** a window is read for the first time already below its threshold
- **THEN** no alert fires; the state is recorded without a crossing

### Requirement: One-shot semantics and re-arming

A window SHALL produce at most one alert per crossing. It SHALL re-arm only
after its remaining fraction reaches or exceeds the threshold again, whether by
recovery or by a window reset.

#### Scenario: No repeat while below

- **WHEN** five consecutive refreshes keep a window below its threshold
- **THEN** exactly one alert was delivered

#### Scenario: Re-arm after reset

- **WHEN** a window returns to `0.90` after a reset and later falls to `0.15`
- **THEN** a second alert fires on the second crossing

### Requirement: No alert on launch or reload

Alert state SHALL be restored without firing. A window already below its
threshold at launch, after a configuration reload, or after a provider is
re-enabled SHALL NOT produce an alert until it crosses again.

#### Scenario: Launch below threshold

- **WHEN** the application starts and a window is already at `0.10` with a threshold of `0.20`
- **THEN** no notification is delivered

#### Scenario: Reload below threshold

- **WHEN** the user reloads the configuration and an unchanged window is still below its threshold
- **THEN** no notification is delivered

### Requirement: Alert state persistence

The armed or disarmed state of each window SHALL persist across application
launches, keyed by provider identifier and window identifier. The storage
mechanism is an implementation detail.

#### Scenario: Restart does not re-fire

- **WHEN** the application is quit while a window is below its threshold and relaunched
- **THEN** no notification is delivered for that unchanged window

### Requirement: Notification content

An alert notification SHALL name the provider, the window label, the remaining
percentage and the threshold, localised in the user's language. It MUST NOT
contain any credential or raw endpoint payload.

#### Scenario: Notification text

- **WHEN** Claude Teams' 5-hour window reaches `18%` with a threshold of `20%`
- **THEN** the notification names the provider, the window, `18%` and `20%`

### Requirement: Grouping per refresh

At most one notification SHALL be delivered per refresh cycle. When several
windows cross in the same cycle, a single grouped notification SHALL name the
number of windows concerned and the lowest remaining percentage.

#### Scenario: Several crossings

- **WHEN** two windows cross their thresholds in the same refresh
- **THEN** one grouped notification is delivered naming both and the lowest value

### Requirement: Authorisation handling

Notification authorisation SHALL be requested on first need and MUST NOT be
requested at launch. When authorisation is refused, every other feature SHALL
remain functional, and the popover SHALL display that alerts are disabled with
a way to reach the system notification settings.

#### Scenario: Refusal does not break the app

- **WHEN** the user refuses notification authorisation
- **THEN** quota display, history and configuration keep working, and the popover states that alerts are disabled

#### Scenario: No prompt at launch

- **WHEN** the application launches for the first time
- **THEN** the authorisation prompt is not shown before an alert would actually be needed

### Requirement: Stale data never alerts

An alert SHALL be computed only from a successful refresh. A failed refresh, or
a retained last-good snapshot, MUST NOT trigger or suppress a crossing on its
own.

#### Scenario: Failure does not fire

- **WHEN** a provider's refresh fails while its last good value is below the threshold
- **THEN** no additional notification is delivered because of the failure

### Requirement: Notification activation

Activating an alert notification SHALL bring the application forward and open
the detail popover.

#### Scenario: Open from the notification

- **WHEN** the user clicks the notification
- **THEN** the popover opens on the provider concerned
