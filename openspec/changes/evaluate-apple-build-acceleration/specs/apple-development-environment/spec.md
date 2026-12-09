## ADDED Requirements

### Requirement: Apple build agent evaluation preserves least authority
Optional Apple build agent integrations MUST preserve workspace and simulator ownership, bounded operations and native CLI reproducibility.

#### Scenario: AI build tool requests distribution or host mutation
- **WHEN** an optional build agent requests signing, Apple login, distribution, global configuration change or unrelated workspace access
- **THEN** the operation is denied within the credential-free build capability
- **AND** no credentials or privileged host operations are made available

### Requirement: Apple build optimization preserves verification and trust
Apple development build cache and remote-build candidates SHALL be separately approved, pinned and evaluated against equivalent baseline inputs, with cold/warm evidence and rollback. Apple SDK/runtime redistribution, developer credentials, and write authority for untrusted PRs MUST NOT be included. Cache reuse MUST NOT replace required test execution or misrepresent native build coverage.

#### Scenario: Cached artifact has incompatible toolchain identity
- **WHEN** SDK, Xcode build, architecture, configuration or dependency identity differs from the authorized artifact
- **THEN** reuse is rejected and the normal compatible build is used
- **AND** the mismatch is recorded

#### Scenario: Shared cache data is corrupt or untrusted
- **WHEN** integrity, authorization or provenance cannot be verified
- **THEN** the artifact is rejected and the affected experiment is stopped or isolated
- **AND** the existing trusted build and verification path remains available

#### Scenario: Remote build candidate lacks isolation or budget approval
- **WHEN** remote Apple build infrastructure cannot establish trust, cleanup, authorization, cost or legal compatibility
- **THEN** adoption is deferred and existing local/hosted native verification remains
- **AND** untrusted PRs are not executed on persistent trusted hosts
