## ADDED Requirements

### Requirement: Accessory application lifecycle

Quotaful SHALL run as a macOS accessory application: exactly one menu bar
status item, no Dock icon and no main window. It SHALL stay resident while
running and SHALL stop only through its quit action.

#### Scenario: Launch

- **WHEN** the application launches
- **THEN** one status item appears, with no Dock icon and no window

#### Scenario: Quit

- **WHEN** the user triggers the quit action
- **THEN** the application terminates and the status item disappears

### Requirement: Focus mode rendering

In `focus` display mode, the status item SHALL render one pie gauge followed by the
rounded focus value for the selected display basis. When no fraction
is known, it SHALL render the glyph alone.

The label MUST fit a single status item: one glyph plus at most four characters
(for example `32%`). It MUST NOT contain free text.

#### Scenario: Value displayed

- **WHEN** the aggregate remaining fraction is `0.3233`
- **THEN** the label shows the glyph and `32%`

#### Scenario: No data

- **WHEN** no fraction is known
- **THEN** the label shows the glyph alone

### Requirement: Text mode rendering

In `text` display mode, the status item SHALL render one pie gauge followed by the
rounded focus value and a basis suffix: `left` for remaining, `used` for used,
localised.

#### Scenario: Explicit suffix

- **WHEN** display mode is `text` and the aggregate is `0.41`
- **THEN** the English label reads `41% left`

### Requirement: Multi mode rendering

In `multi` display mode, the status item SHALL render one compact chip per icon
slot, in configuration order.

- A provider slot SHALL display the mean of that provider's window fractions for
  the selected display basis.
- A window slot SHALL display that window's fraction for the selected display
  basis.
- Each chip SHALL render a compact pie gauge followed by its percentage.
- A chip with no known fraction SHALL display an explicit unknown marker.
- When no slot is configured, the status item SHALL render a single fallback
  glyph.

#### Scenario: Order and targets

- **WHEN** slots declare Claude then an Ollama window
- **THEN** the Claude chip renders first, followed by the Ollama window chip

#### Scenario: Provider slot aggregates its own windows

- **WHEN** a provider reports windows at `0.80` and `0.20` and has a provider slot
- **THEN** its chip shows `50%`

#### Scenario: Unknown window slot

- **WHEN** a window slot targets a window not reported at this refresh
- **THEN** the chip shows the unknown marker and keeps its position

#### Scenario: No slot configured

- **WHEN** the configuration declares no icon slot
- **THEN** the status item shows one fallback glyph

### Requirement: Click opens the detail popover

Clicking the status item SHALL open a popover anchored to it. The popover SHALL
close when it loses focus.

#### Scenario: Open and dismiss

- **WHEN** the user clicks the status item
- **THEN** the popover opens, and closes when focus moves elsewhere

### Requirement: Popover content

The popover SHALL list every enabled provider, including those without an icon
slot. A readable provider SHALL list each of its windows with label, remaining
amount, limit, unit, percentage, and reset instant when known. An unreadable
provider SHALL show its unavailability reason and no quota values.

The popover SHALL expose a header with the application name and its subtitle,
and a footer with the last refresh instant, a refresh action, a configuration
action, a reload action and a quit action.

#### Scenario: Readable provider

- **WHEN** a provider reports a window with `used: 38`, `limit: 100`, `unit: "%"`
- **THEN** its card shows `62% remaining` and a quota bar

#### Scenario: Unreadable provider

- **WHEN** a provider cannot read its source
- **THEN** its card shows the reason and no bar or percentage

#### Scenario: Footer actions

- **WHEN** the popover is open
- **THEN** the last refresh instant and the refresh, configuration, reload and quit actions are visible

### Requirement: Non-blocking status notices

The popover SHALL surface configuration errors, refresh failures and the empty
state without blocking the rest of the content.

- A configuration error SHALL be shown with its JSON path.
- A refresh failure after a previous success SHALL be shown as a notice
  carrying the last successful snapshot instant, while the last good values
  stay visible.
- When no provider is enabled, the popover SHALL explain how to enable one.

#### Scenario: Stale data notice

- **WHEN** a provider's refresh fails after a success
- **THEN** its last good values remain visible and a notice names the instant they were produced

#### Scenario: No provider enabled

- **WHEN** the configuration enables no provider
- **THEN** the popover explains that a provider must be enabled

### Requirement: Provider marks

The menu bar chips and the provider cards SHALL use the provider's bundled brand
mark when one is available: the monochrome template in the menu bar, the colour
variant in the popover. When no mark is bundled, the SF Symbol named by the
provider SHALL be used instead. Brand marks identify their owners and SHALL be
credited in the repository.

#### Scenario: Colour mark in the popover

- **WHEN** a provider card is rendered
- **THEN** the colour brand mark is displayed

#### Scenario: Template mark in the menu bar

- **WHEN** a provider chip is rendered
- **THEN** the monochrome template is displayed and follows the menu bar tint

#### Scenario: Missing mark

- **WHEN** a provider has no bundled mark
- **THEN** its SF Symbol is displayed

### Requirement: Display basis rendering

The menu bar, the chips, the popover percentages and the bars SHALL render the
fraction selected by `displayBasis`: remaining or used.

A window's used fraction SHALL be `used / limit` when the limit is positive, and
unknown otherwise. A window pending reset SHALL remain unknown in both bases.
Alert thresholds SHALL remain expressed on the remaining fraction.

#### Scenario: Focus shows used

- **WHEN** `displayBasis` is `used` and the mean remaining fraction is `0.32`
- **THEN** the focus label shows `68%`

#### Scenario: Bar fills with used

- **WHEN** `displayBasis` is `used` and a window is 82% used
- **THEN** its bar is 82% filled

#### Scenario: Unknown stays unknown

- **WHEN** a window has no known fraction and `displayBasis` is `used`
- **THEN** the value renders as unknown, not as `100%`

#### Scenario: Danger is never hidden

- **WHEN** `displayBasis` is `used` and a window has 5% remaining
- **THEN** its bar is still red

### Requirement: Colour coding

Quota sectors and percentages SHALL be coloured from the remaining fraction,
whatever the display basis:

- red at `10%` remaining or less;
- orange at `25%` remaining or less;
- green otherwise in the remaining basis, blue otherwise in the used basis.

#### Scenario: Orange threshold

- **WHEN** a window has `24%` remaining
- **THEN** its sector is orange

#### Scenario: Red threshold

- **WHEN** a window has `8%` remaining
- **THEN** its sector is red

#### Scenario: Normal colour follows the basis

- **WHEN** a window has `60%` remaining
- **THEN** its sector is green in the remaining basis and blue in the used basis

### Requirement: Pie representation

A quota SHALL be rendered as a circle with a grey background and a pie sector
whose angle is the fraction for the selected display basis, starting at twelve
o'clock and turning clockwise. The weekly window SHALL drive the sector.

When the inner-gauge option is enabled, the 5-hour window SHALL be rendered as
a smaller sector in the centre, with its own colour from the same thresholds.

Windows other than the weekly and 5-hour ones SHALL be exposed as at most two
tooltips with a distinct colour. They MUST NOT be drawn as additional sectors.

#### Scenario: Weekly sector

- **WHEN** the weekly window has `72%` remaining and the basis is remaining
- **THEN** the sector spans `72%` of the circle

#### Scenario: Inner 5-hour sector

- **WHEN** the inner-gauge option is enabled and the 5-hour window has `94%` remaining
- **THEN** a smaller central sector spans `94%` of the inner circle

#### Scenario: Other windows as tooltips

- **WHEN** a provider reports a third window
- **THEN** it appears as a tooltip, not as a third sector

### Requirement: Extended card layout

A provider card SHALL place the service mark on the left and three groups on
the right: the weekly group with the pie, the 5-hour group with its value, and
an others group holding at most two tooltips.

#### Scenario: Three groups

- **WHEN** a provider reports a weekly window and a 5-hour window
- **THEN** its card shows the mark, the weekly group and the 5-hour group, plus an empty others group

### Requirement: Accessibility

Each status item and provider card SHALL expose an accessibility label naming
the provider or the aggregate and the percentage for the selected display
basis. The glyph MUST NOT
be the only carrier of information.

#### Scenario: Screen reader output

- **WHEN** a screen reader focuses the status item with an aggregate of `32%`
- **THEN** it announces the application name and `32% remaining`

### Requirement: Localisation

Every user-visible string SHALL come from a localisation table shipped with the
application, in French and English. String Catalogs are out of scope because
they require Xcode, while the project builds with Command Line Tools only. The active language SHALL follow the system language, falling back to
English. Numbers, percentages and dates SHALL use the user's locale.

#### Scenario: French system

- **WHEN** the system language is French
- **THEN** the interface strings are French and the percentages use French number formatting

#### Scenario: Unsupported language

- **WHEN** the system language is neither French nor English
- **THEN** the interface falls back to English

### Requirement: Popover size and refresh state

The popover content width SHALL be between `320` and `400` points. While a
refresh is in flight, the refresh action SHALL be disabled and the existing
values SHALL remain visible.

#### Scenario: Refresh in flight

- **WHEN** a refresh is running
- **THEN** the refresh action is disabled and the previous values stay on screen
