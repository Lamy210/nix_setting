## ADDED Requirements

### Requirement: Credential-free Apple toolchain discovery and selection
SchneeForge SHALL provide read-only bounded discovery of native Apple toolchains and project-scoped selection on supported macOS hosts. Discovery MUST distinguish Xcode version/build, SDK, simulator runtime and execution platform, preserve global host configuration, and reject invalid explicit selections without fallback. Unsupported hosts and incomplete evidence MUST NOT report native readiness.

#### Scenario: Explicit Xcode pin is missing
- **WHEN** a project selects an Xcode build that is not installed
- **THEN** diagnostics report missing or mismatch and do not select another Xcode
- **AND** no global xcode-select, installation, license or credential action is performed

#### Scenario: Concurrent projects select different Xcode installations
- **WHEN** two authorized builds select different installed Xcode toolchains
- **THEN** each subprocess uses its own verified DEVELOPER_DIR and absolute tool paths
- **AND** the global Xcode selection remains unchanged

#### Scenario: Native runtime is not available
- **WHEN** the host is Linux/WSL or the selected iOS Simulator runtime is absent
- **THEN** the corresponding native stage is unsupported or missing, not verified
- **AND** common-language checks remain independently available

### Requirement: Standalone Apple and Flutter development environments
Swift/iOS/Flutter development environments SHALL preserve independent reproducible dependency locks and existing cross-platform templates. Apple native builds MUST use an explicitly verified host Xcode/SDK and SHALL support credential-free simulator validation and unsigned device compile/link where the fixture supports it. Apple Developer identity, certificate, provisioning, IPA distribution, TestFlight and physical device acceptance MUST NOT be required or claimed.

#### Scenario: Standalone Flutter template is copied outside the repository
- **WHEN** the developer copies the template to an independent directory with its lock
- **THEN** common Flutter checks resolve without the parent repository
- **AND** on an accepted macOS host the iOS fixture can build without Apple Developer credentials

#### Scenario: Unsigned device compilation completes
- **WHEN** an iphoneos fixture compiles and links with developer signing disabled
- **THEN** the evidence records unsigned device build only
- **AND** it does not claim installability, physical device execution, signed IPA or distribution readiness

### Requirement: Isolated Apple build and simulator execution
Apple development validation SHALL use owned workspace, derived data and simulator identities, bounded execution and cleanup. Test success MUST require actual executed assertions and appropriate evidence. Optional build-agent integrations MUST preserve the same authority boundary and native CLI reproducibility.

#### Scenario: Simulator test runs successfully
- **WHEN** an authorized fixture boots a dedicated compatible simulator and executes tests
- **THEN** the result includes toolchain identity, simulator identity, test count and result evidence
- **AND** only the owned simulator and temporary outputs are cleaned up

#### Scenario: Test runtime fails or no tests execute
- **WHEN** boot times out, the runtime is missing, result evidence is absent or zero tests execute
- **THEN** the stage is non-success and records the cause
- **AND** no other simulator is erased or reset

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
