## ADDED Requirements

### Requirement: Configuration location and lifecycle

Quotaful SHALL read its configuration from
`~/Library/Application Support/Quotaful/config.json` as UTF-8 JSON. It SHALL
create that file with default content when it is absent, and MUST NOT
overwrite an existing file on launch.

#### Scenario: First launch

- **WHEN** the application launches and the configuration file does not exist
- **THEN** the directory and file are created under `Application Support/Quotaful/` with the default content

#### Scenario: Existing configuration preserved

- **WHEN** the application launches and a readable file already exists
- **THEN** the file is left untouched and its content is applied

### Requirement: Lenient decoding and defaults

Every top-level field and every provider field except `id` and `kind` SHALL be
optional. Absent fields SHALL take documented defaults: `displayMode: "focus"`,
`refreshIntervalSeconds: 300`, `enabled: true`, `acquisition.type: "api"`,
`alertThreshold: 0.20`.

#### Scenario: Minimal provider entry

- **WHEN** a provider entry declares only `id` and `kind`
- **THEN** it is accepted with `enabled: true`, `acquisition.type: "api"` and the default threshold

#### Scenario: Empty file object

- **WHEN** the file contains `{}`
- **THEN** the application runs with the documented defaults

### Requirement: Unknown keys tolerated

Unknown JSON keys SHALL be ignored rather than rejected.

#### Scenario: Forward compatibility

- **WHEN** the file declares a key this build does not know
- **THEN** the key is ignored and the remaining configuration is applied

### Requirement: Provider identity and kind validation

Each provider SHALL declare a non-empty `id`, unique within the file, and a
`kind` registered by the application. A duplicate `id`, an empty `id` or an
unknown `kind` SHALL fail decoding with an error naming the JSON path.

#### Scenario: Duplicate identifier

- **WHEN** two entries declare `id: "claude-teams"`
- **THEN** decoding fails and the error names the second entry's path

#### Scenario: Unknown kind

- **WHEN** an entry declares `kind: "acme"`
- **THEN** decoding fails and the error names `providers[n].kind`

### Requirement: Display mode

`displayMode` SHALL be `focus` or `multi`. A legacy `text` value SHALL be
accepted and treated as `focus`; any other value SHALL fail decoding.

#### Scenario: Invalid mode

- **WHEN** the file declares `displayMode: "grid"`
- **THEN** decoding fails and the error names the field

### Requirement: Inner gauge option

The configuration SHALL accept `innerGauge`, a boolean defaulting to `true`,
which controls whether the 5-hour window is rendered as the inner sector.

#### Scenario: Disabled inner gauge

- **WHEN** the file declares `"innerGauge": false`
- **THEN** the pie shows only the weekly sector

### Requirement: Percentage option

The configuration SHALL accept `showPercentage`, a boolean defaulting to
`false`, which controls whether the weekly percentage is drawn next to the pie.

#### Scenario: Hidden by default

- **WHEN** the file does not declare `showPercentage`
- **THEN** the status items show pies without percentages

### Requirement: Display basis

The configuration SHALL accept `displayBasis`, either `remaining` or `used`,
defaulting to `remaining`. Any other value SHALL fail decoding.

#### Scenario: Default basis

- **WHEN** `displayBasis` is absent
- **THEN** the application displays the remaining quota

#### Scenario: Used basis

- **WHEN** the file declares `"displayBasis": "used"`
- **THEN** the menu bar and the popover display the used quota

#### Scenario: Invalid basis

- **WHEN** the file declares `"displayBasis": "both"`
- **THEN** decoding fails and the error names the field

### Requirement: Icon slots

The `icons` array SHALL define the multi-mode menu bar order. Each slot SHALL
target either a provider or one window of a provider.

- A slot referencing an unknown provider SHALL fail decoding, naming the slot
  index.
- A slot referencing a provider that is disabled SHALL fail decoding, naming
  the slot index.
- A slot referencing a window the provider does not currently report SHALL
  render an explicit unknown marker, because windows are runtime data.

#### Scenario: Order preserved

- **WHEN** `icons` declares Claude then Ollama
- **THEN** the menu bar renders Claude's chip before Ollama's

#### Scenario: Unknown provider reference

- **WHEN** a slot targets `provider: "missing"`
- **THEN** decoding fails and the error names `icons[n].provider`

#### Scenario: Window not currently reported

- **WHEN** a slot targets window `weekly` and the provider reports no weekly window at this refresh
- **THEN** the slot renders an unknown marker and stays in place

### Requirement: Refresh cadence

`refreshIntervalSeconds` SHALL be an integer. Values below `30` SHALL be
clamped to `30`. A non-integer value SHALL fail decoding.

#### Scenario: Aggressive interval clamped

- **WHEN** the file declares `refreshIntervalSeconds: 5`
- **THEN** the scheduler refreshes no more often than every 30 seconds

#### Scenario: Invalid type

- **WHEN** the file declares `refreshIntervalSeconds: "often"`
- **THEN** decoding fails and the error names the field

### Requirement: Alert threshold

Each provider SHALL accept `alertThreshold` in the closed range `[0, 1]`,
defaulting to `0.20` and applying to all of its windows. A manual window entry
MAY override it with its own `alertThreshold`. A value outside the range SHALL
fail decoding.

#### Scenario: Provider-level threshold

- **WHEN** a provider declares `alertThreshold: 0.10`
- **THEN** every window of that provider alerts below 10% remaining

#### Scenario: Out of range

- **WHEN** a provider declares `alertThreshold: 1.5`
- **THEN** decoding fails and the error names the field

### Requirement: No credentials in configuration

The configuration MUST NOT be a credential store. No field SHALL be interpreted
as a token, API key or password, and credential-shaped unknown keys SHALL be
ignored.

#### Scenario: Credential-shaped key ignored

- **WHEN** the file contains `"apiKey": "…"`
- **THEN** the value is ignored, never read, logged or used

### Requirement: Error reporting and degraded operation

When the file cannot be decoded, the application SHALL keep running on the last
valid configuration, or on the documented defaults at first launch, and SHALL
surface the decoding error with its JSON path in the popover.

#### Scenario: Malformed JSON

- **WHEN** the file contains invalid JSON
- **THEN** the application keeps running, the previous configuration stays active, and the popover shows the error

### Requirement: Reload action

The popover SHALL provide a reload action that re-reads the file and applies it
without restarting the application. Watching the file for changes is out of
scope for v1.

#### Scenario: Apply an edit

- **WHEN** the user edits the file and triggers reload
- **THEN** the new configuration is applied and the visible state reflects it

### Requirement: Configuration window

The popover SHALL open a settings window instead of revealing the raw file.
The window SHALL let the user edit the display mode, the refresh cadence, each
provider's enabled flag, display name, acquisition type and alert threshold,
and the icon slots.

The window SHALL validate on save, SHALL write nothing when the configuration
is incoherent, and SHALL show the offending JSON path. A secondary action MAY
reveal the raw file for settings the form does not expose, such as manual
windows.

#### Scenario: Open the settings window

- **WHEN** the user triggers the configuration action from the popover
- **THEN** a settings window opens with the current configuration pre-filled

#### Scenario: Save a valid change

- **WHEN** the user changes the display mode and saves
- **THEN** the file is written and the menu bar reflects the new mode without a restart

#### Scenario: Refuse an incoherent change

- **WHEN** the user disables a provider that still has an icon slot and saves
- **THEN** the save is refused, the file is untouched, and the error names `icons[n].provider`

#### Scenario: Cancel discards

- **WHEN** the user cancels
- **THEN** no file is written and the running configuration is unchanged

### Requirement: Default configuration

On first launch the created file SHALL enable the three provider kinds with
`api` acquisition and one icon slot per provider, in the order Claude Teams,
Google AI, Ollama Cloud.

#### Scenario: Default content is usable

- **WHEN** the default file is created
- **THEN** the three providers are enabled and each has one icon slot
