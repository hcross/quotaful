## ADDED Requirements

### Requirement: Authentication status

For each provider, the settings window SHALL display whether a credential is
detected and through which source: the Claude credentials file, the Claude
keychain item, the Antigravity CLI, the Gemini CLI credentials file, a session Ollama API key, a
stored Ollama API key, `OLLAMA_API_KEY`, or the Ollama device key.

#### Scenario: Detected through the Claude file

- **WHEN** `~/.claude/.credentials.json` exists
- **THEN** the Claude entry reports that source as detected

#### Scenario: Nothing detected

- **WHEN** no Ollama credential exists
- **THEN** the Ollama entry reports that no credential was detected and names the two supported paths

### Requirement: Guided CLI login

Each provider entry SHALL offer a connect action that launches the provider's
official login command in Terminal: `claude` or `agy login`. Ollama has no login command for balance; its entry point is the API key page. The
command SHALL be a fixed string from the application; user input MUST NOT be
interpolated. When the command is not installed, the action SHALL report it and
MUST NOT launch Terminal.

#### Scenario: Ollama opens the keys page

- **WHEN** the user triggers the Ollama action
- **THEN** the API key page opens instead of Terminal

#### Scenario: Launch the Claude login

- **WHEN** the user triggers connect for Claude
- **THEN** Terminal opens and runs `claude`

#### Scenario: Command absent

- **WHEN** the login command is not found on the login shell
- **THEN** the window reports the missing command and Terminal is not launched

### Requirement: Credential preference

For Ollama, credentials SHALL resolve in this order: session API key,
`OLLAMA_API_KEY`, then the keychain stored key. Claude and Google SHALL use
their CLI-issued credentials only.

#### Scenario: Session key wins

- **WHEN** a key is entered in the window for the current session
- **THEN** it is used before the environment and the device key

### Requirement: Status without prompts

Authentication status queries SHALL NOT prompt. Existence SHALL be checked with
a metadata-only keychain query that skips authentication UI.

#### Scenario: Opening the settings window

- **WHEN** the user opens the settings window
- **THEN** no password or Touch ID prompt appears

### Requirement: Cached credential access

Credential reads SHALL be cached in memory: the Claude OAuth token for ten
minutes, and the stored Ollama key for the application lifetime. A refresh
SHALL reuse the cache instead of reading the keychain again.

#### Scenario: Repeated refreshes

- **WHEN** three refreshes happen within ten minutes
- **THEN** the Claude token is read from the keychain once

### Requirement: Credential persistence without repeated prompts

After a first successful read, Quotaful SHALL mirror the Claude token in its own
login-keychain item and reuse it until it expires. The stored Ollama key SHALL
be read silently from the login keychain; the application MUST NOT add its own
per-launch authentication gate.

Authentication prompts SHALL therefore occur only when macOS itself requires
access to another tool's keychain item, typically once after an application
update changes the ad-hoc signature.

#### Scenario: One prompt per token lifetime

- **WHEN** the Claude token is read for the first time
- **THEN** macOS may ask once, and later launches read the mirrored copy without prompting

#### Scenario: Ollama key read silently

- **WHEN** a stored Ollama key exists and the login keychain is unlocked
- **THEN** it is read without an additional password or Touch ID prompt

#### Scenario: Rejected token

- **WHEN** the usage endpoint answers `401`
- **THEN** the mirrored token is cleared and the next read takes the fresh one

### Requirement: API key handling

An Ollama API key entered in the settings window SHALL be usable for the
session without being written anywhere. The window SHALL offer an explicit
remember option that stores the key in the macOS Keychain. The key MUST NOT be
written to the configuration file or to the history store.

#### Scenario: Not remembered

- **WHEN** the user applies a key without remembering it
- **THEN** the key is used until the application quits and is absent from disk

#### Scenario: Remembered

- **WHEN** the user enables the remember option and applies the key
- **THEN** the key is stored in the Keychain and reused after a relaunch

#### Scenario: Forgotten

- **WHEN** the user clears the stored key
- **THEN** the Keychain item is deleted and the next resolution falls back

### Requirement: No restart after a credential change

The application SHALL use a new credential on the next refresh, after a CLI
login or after an API key is applied or cleared, without restarting.

#### Scenario: Refresh after login

- **WHEN** the user completes the login in Terminal and refreshes
- **THEN** the provider is queried with the new credential
