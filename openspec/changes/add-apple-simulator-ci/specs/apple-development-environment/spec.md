## ADDED Requirements

### Requirement: Isolated Apple build and simulator execution
Apple development validation SHALL use owned workspace, derived data and simulator identities, bounded execution and cleanup. Test success MUST require actual executed assertions and appropriate evidence.

#### Scenario: Simulator test runs successfully
- **WHEN** an authorized fixture boots a dedicated compatible simulator and executes tests
- **THEN** the result includes toolchain identity, simulator identity, test count and result evidence
- **AND** only the owned simulator and temporary outputs are cleaned up

#### Scenario: Test runtime fails or no tests execute
- **WHEN** boot times out, the runtime is missing, result evidence is absent or zero tests execute
- **THEN** the stage is non-success and records the cause
- **AND** no other simulator is erased or reset
