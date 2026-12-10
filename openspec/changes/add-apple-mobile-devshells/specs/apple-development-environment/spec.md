## ADDED Requirements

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
