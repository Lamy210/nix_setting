## ADDED Requirements

### Requirement: Credential-free Apple development canary isolation
An Apple development canary SHALL verify explicit native Xcode, SDK and simulator contracts without Apple Developer credentials or distribution. Its introduction MUST preserve existing required contexts, stable macOS matrix, release-artifact gate, and preview isolation. Any stable Xcode pin migration or required-check change MUST undergo separate approved change and equivalent native acceptance.

#### Scenario: Independent iOS canary executes
- **WHEN** an approved Apple development canary runs on a native supported macOS host
- **THEN** it records OS/architecture/Xcode build/SDK/runtime and separate compile, simulator runtime and test outcomes
- **AND** it does not require a developer certificate, provisioning profile, signed IPA or App Store Connect access

#### Scenario: Canary is missing a simulator runtime or fails
- **WHEN** the Apple development canary cannot build or execute its expected fixture
- **THEN** the canary records the actual non-success or unsupported state
- **AND** it neither changes existing required gate outcomes nor claims successful native runtime acceptance

#### Scenario: A future Xcode release becomes available
- **WHEN** a new Xcode version is proposed for stable use
- **THEN** an independent candidate validates the explicit runner and toolchain, existing macOS/DMG and Apple development contracts
- **AND** existing stable pins and release gates are not silently replaced
