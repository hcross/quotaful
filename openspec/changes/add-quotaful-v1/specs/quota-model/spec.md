## ADDED Requirements

### Requirement: Snapshot shape

A provider snapshot SHALL carry either one or more quota windows or exactly
one unavailability reason. It MUST NOT carry both, and MUST NOT carry neither.

#### Scenario: Available snapshot

- **WHEN** an adapter reads its source successfully
- **THEN** the snapshot carries at least one quota window and no unavailability reason

#### Scenario: Unavailable snapshot

- **WHEN** an adapter cannot read its source
- **THEN** the snapshot carries an unavailability reason and zero quota windows

### Requirement: Window fields

Every quota window SHALL declare a stable identifier unique within its
provider, a human-readable label, a used amount, a limit and a unit label. It
MAY declare a reset timestamp.

#### Scenario: Complete window

- **WHEN** an adapter reports a window with identifier, label, used, limit and unit
- **THEN** the window is accepted and rendered

#### Scenario: Incomplete window

- **WHEN** an adapter emits a window missing a required field
- **THEN** that window is rejected and reported as an adapter defect, and the remaining windows of the snapshot are still rendered

### Requirement: Remaining computation

The remaining amount SHALL be computed as `max(0, limit - used)`. The remaining
fraction SHALL be `remaining / limit` when the limit is strictly positive, and
SHALL be unknown otherwise.

#### Scenario: Partial consumption

- **WHEN** a window declares `used: 38` and `limit: 100`
- **THEN** remaining is `62` and the remaining fraction is `0.62`

#### Scenario: Over-consumption clamps at zero

- **WHEN** a window declares `used: 120` and `limit: 100`
- **THEN** remaining is `0` and the remaining fraction is `0.0`

#### Scenario: Non-positive limit is unknown

- **WHEN** a window declares `limit: 0`
- **THEN** its remaining fraction is unknown

### Requirement: Unknown limits are never fabricated

A window whose remaining fraction is unknown MUST NOT be counted as `0%` or
`100%` in any display or aggregation. It SHALL be rendered with an explicit
unknown marker.

#### Scenario: Unknown window excluded from aggregation

- **WHEN** one window has an unknown fraction and another is at `0.40`
- **THEN** the focus value is `40%`, not `0%` and not `20%`

### Requirement: Reset timestamps

A reset timestamp, when present, SHALL be an ISO-8601 instant. A window whose
reset timestamp is at or before the current time SHALL be treated as **pending
reset**: the UI MUST NOT display its percentage, and SHALL display a pending
reset state instead.

#### Scenario: Window past its reset

- **WHEN** a window declares a reset timestamp earlier than now
- **THEN** the UI shows the pending reset state and no percentage

#### Scenario: Window before its reset

- **WHEN** a window declares a reset timestamp later than now
- **THEN** the UI shows the percentage and may show the reset instant

### Requirement: Focus aggregation

The focus value SHALL be the arithmetic mean of the remaining fractions across
every window of every enabled provider. Windows whose remaining fraction is
unknown SHALL be excluded from both the sum and the count. When no fraction is
known, the focus value SHALL be absent.

#### Scenario: Mean of three windows

- **WHEN** windows report `18%`, `24%` and `55%` remaining
- **THEN** the focus fraction is `(0.18 + 0.24 + 0.55) / 3 = 0.3233`

#### Scenario: Per-window aggregation

- **WHEN** one provider reports a monthly window at `0.80` and a 5-hour window at `0.15`, and another provider reports `0.40`
- **THEN** the focus fraction is `(0.80 + 0.15 + 0.40) / 3 = 0.45`

#### Scenario: Unknown fractions excluded from the count

- **WHEN** one window has an unknown fraction and two report `0.40` and `0.60`
- **THEN** the focus fraction is `(0.40 + 0.60) / 2 = 0.50`

#### Scenario: Nothing known

- **WHEN** no window reports a known fraction
- **THEN** the focus value is absent

### Requirement: Units are opaque

The unit label SHALL be presented to the user as-is. The model MUST NOT convert
amounts between units, sum amounts of different units, or compare their
magnitudes.

#### Scenario: Mixed units are never summed

- **WHEN** one window reports `tokens` and another reports `USD`
- **THEN** no total is computed across them

### Requirement: Snapshot identity and instant

Every snapshot SHALL carry a stable identifier matching its configuration
entry, a display name, a symbol and the instant at which it was produced.

#### Scenario: Snapshot carries its origin

- **WHEN** an adapter returns a snapshot
- **THEN** the snapshot identifies the provider entry and the production instant
