## ADDED Requirements

### Requirement: Storage layout and format

Quota history SHALL be stored under
`~/Library/Application Support/Quotaful/history/`, in one append-only JSONL
file per UTC day, named `YYYY-MM-DD.jsonl`. Each line SHALL be one sample:

```json
{"v":1,"ts":"2026-12-05T14:32:00Z","provider":"claude-teams","window":"5h","used":18,"limit":100,"unit":"%"}
```

The store MUST contain no credential, no raw endpoint payload and no free-form
text.

#### Scenario: Sample appended

- **WHEN** a refresh succeeds for a window
- **THEN** one line is appended to the current day's file with the provider, window, used, limit and unit

#### Scenario: Nothing else recorded

- **WHEN** a sample is written
- **THEN** it contains no token, header, URL or response body

### Requirement: Sampling rule

A sample SHALL be recorded per window after each successful refresh only. An
identical consecutive sample, meaning the same `used`, `limit` and `unit` for
the same provider and window, SHALL be collapsed. A failed refresh SHALL record
nothing.

#### Scenario: Unchanged value collapsed

- **WHEN** three consecutive refreshes report the same used and limit for a window
- **THEN** only the first of them is appended

#### Scenario: Failure records nothing

- **WHEN** a provider's refresh fails
- **THEN** no sample is written for that provider

### Requirement: Retention

The store SHALL retain 30 days of samples. Day files older than 30 days SHALL
be pruned at launch and at most once per day thereafter.

#### Scenario: Old file pruned

- **WHEN** a day file is older than 30 days
- **THEN** it is deleted at the next prune

#### Scenario: Recent files kept

- **WHEN** a day file is 29 days old
- **THEN** it is retained

### Requirement: Query ranges

The popover SHALL offer three ranges: 6 hours, 24 hours and 7 days, defaulting
to 24 hours. The selected range SHALL apply to every window chart.

#### Scenario: Range applies globally

- **WHEN** the user selects 6 hours
- **THEN** every window chart shows the last 6 hours

### Requirement: Downsampling

When a range would exceed 400 points for one window, the series SHALL be
downsampled by averaging samples into hourly buckets. Downsampling MUST NOT
invent points where no sample exists.

#### Scenario: Seven days downsampled

- **WHEN** the 7-day range is selected
- **THEN** each window series is aggregated into at most one point per hour

### Requirement: Chart rendering

Each readable window SHALL render a trend line for the selected range, in the
popover. Absence of samples SHALL render as a gap, never as a zero value. The
current value SHALL remain visible even when the range contains no history.

#### Scenario: Gap not zeroed

- **WHEN** a window has no samples for part of the range
- **THEN** the line shows a gap rather than dropping to zero

#### Scenario: No history at all

- **WHEN** the store is empty
- **THEN** the current value is displayed and the chart area indicates that no history is available

### Requirement: Schema versioning

Every sample SHALL carry a schema version. A line whose version or shape is not
understood SHALL be ignored without failing the read.

#### Scenario: Unknown version ignored

- **WHEN** a line declares an unknown schema version
- **THEN** it is skipped and the remaining lines are read

### Requirement: Corruption tolerance

A malformed line or an unreadable day file SHALL be skipped. History problems
MUST NOT prevent live quota from being displayed.

#### Scenario: Malformed line skipped

- **WHEN** a day file contains an invalid JSON line
- **THEN** that line is skipped and the valid lines are still charted

#### Scenario: Gauge unaffected

- **WHEN** the history directory is unreadable
- **THEN** the menu bar and the provider cards still display live quota

### Requirement: Write failure handling

When a sample cannot be written, history SHALL be reported as disabled in the
popover, and every other feature SHALL remain functional. Writing attempts SHALL
not block the refresh cycle.

#### Scenario: Read-only directory

- **WHEN** the history directory is not writable
- **THEN** the popover states that history is disabled and quota keeps refreshing

### Requirement: Clearing history

The popover SHALL provide an action that deletes all stored history, after an
explicit confirmation. Clearing MUST NOT affect the current quota values or the
configuration.

#### Scenario: Clear with confirmation

- **WHEN** the user confirms clearing history
- **THEN** all day files are deleted and the charts show no history

#### Scenario: Confirmation required

- **WHEN** the user triggers the clear action and cancels
- **THEN** no file is deleted

### Requirement: No synchronisation or export

History SHALL remain local to the machine. v1 MUST NOT upload, synchronise or
export it.

#### Scenario: No network egress

- **WHEN** samples are recorded or read
- **THEN** no network request is made for history
