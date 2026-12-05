## ADDED Requirements

### Requirement: Repository content language

Repository content SHALL be written in English, with no exception. This applies
to code, comments, documentation, commits, issues and pull requests.

#### Scenario: Non-English contribution

- **WHEN** a change introduces French prose in a repository file
- **THEN** review requests its translation before merge

### Requirement: README contract

The README SHALL contain, in this order: the product name and tagline, status
badges, a "why" section, screenshots or mockups of the three display modes, the
provider support matrix with an honest status per source, install instructions,
the configuration location and example, the credential access disclosure, the
architecture, the roadmap, contributing guidance and the licence.

The provider matrix SHALL distinguish verified sources from best-effort or
manual ones. It MUST NOT present an unverified source as supported.

#### Scenario: Credential access disclosed

- **WHEN** a reader opens the README
- **THEN** it states which ambient credential each provider reads, and that none is stored

#### Scenario: Undocumented Ollama signing

- **WHEN** the README describes the Ollama device-key mode
- **THEN** it states that the scheme comes from the client source and may break, with the API key as the documented fallback

### Requirement: AGENTS.md contract

`AGENTS.md` SHALL state the project purpose and non-goals, the golden rules
(including the honesty rule and the no-credential-storage rule), the repository
map, the architecture invariants, the OpenSpec workflow, the build and test
commands, the procedure for adding a provider, the coding conventions, the
definition of done and the boundaries for agents.

#### Scenario: New contributor path

- **WHEN** a contributor wants to add a provider
- **THEN** `AGENTS.md` gives the ordered steps, including the OpenSpec change and the README matrix update

### Requirement: Licence and notices

The project SHALL be licensed under Apache-2.0, with the full `LICENSE` text and
a `NOTICE` file at the repository root. Source files SHALL carry
`SPDX-License-Identifier: Apache-2.0`.

#### Scenario: Licence present

- **WHEN** the repository is inspected
- **THEN** `LICENSE`, `NOTICE` and the SPDX headers are present and consistent

### Requirement: Continuous integration

CI SHALL run on every push and pull request, on a macOS runner, and SHALL:

1. build in release configuration;
2. run the test suite;
3. validate every OpenSpec change and spec in strict mode.

A failing step SHALL block merge.

#### Scenario: Spec regression blocks merge

- **WHEN** a change makes `openspec validate --all --strict` fail
- **THEN** CI fails and the pull request cannot merge

#### Scenario: Build failure blocks merge

- **WHEN** the release build fails
- **THEN** CI fails

### Requirement: Release and distribution

A semantic-version tag `vX.Y.Z` SHALL produce a GitHub Release carrying the
packaged `.app` (ad-hoc signed) and its checksum. The release process SHALL
update the Homebrew cask in the project tap. Notarisation is out of scope; the
README SHALL state that Homebrew removes the quarantine attribute and that a
manual install requires the documented Gatekeeper step.

#### Scenario: Tagged release

- **WHEN** a `vX.Y.Z` tag is pushed
- **THEN** CI builds the bundle, attaches it and the checksum to the release, and updates the cask

#### Scenario: No notarisation claim

- **WHEN** the README describes installation
- **THEN** it does not claim the bundle is notarised

### Requirement: Local build from source

The project SHALL build and produce a launchable bundle with Command Line Tools
only, through documented commands, with no third-party dependency and no Xcode
requirement.

#### Scenario: Fresh machine

- **WHEN** a developer with Command Line Tools clones the repository and runs the documented build command
- **THEN** a launchable bundle is produced

### Requirement: Security policy

The repository SHALL contain a `SECURITY.md` naming a private reporting channel
and stating that credentials, tokens and personal quota data must never appear
in an issue or a pull request.

#### Scenario: Report path exists

- **WHEN** a researcher wants to report a vulnerability
- **THEN** `SECURITY.md` gives a private channel rather than a public issue

### Requirement: Commit convention and changelog

Commits SHALL follow the gitmoji form `type(scope): :emoji: summary`.
`CHANGELOG.md` SHALL list user-visible changes grouped by type for each released
version.

#### Scenario: Changelog on release

- **WHEN** a version is released
- **THEN** `CHANGELOG.md` contains an entry for it, grouped by change type

### Requirement: Spec-driven source of truth

`openspec/specs/` SHALL be the source of truth for behaviour. A completed change
SHALL be archived so its deltas fold into the main specs, and code MUST NOT
diverge from an approved spec without a new change.

#### Scenario: Change archived

- **WHEN** a change is complete and merged
- **THEN** it is archived and the main specs reflect its requirements
