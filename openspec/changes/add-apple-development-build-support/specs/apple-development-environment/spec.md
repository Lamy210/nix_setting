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

#### Scenario: Explicit selections conflict
- **WHEN** two explicitly supplied toolchain identities conflict or resolution is ambiguous
- **THEN** diagnostics return mismatch or unknown and no native build is started
- **AND** no global Xcode selection or tool resolver precedence is changed

#### Scenario: Tool probe exceeds its resource limit
- **WHEN** a diagnostic subprocess exceeds its timeout or output limit
- **THEN** the affected stage reports unknown or failed with bounded evidence
- **AND** no credentials, entire environment or unrelated user data are printed
