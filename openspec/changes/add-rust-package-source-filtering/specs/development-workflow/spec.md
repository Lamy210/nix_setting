## ADDED Requirements

### Requirement: Nix Rust package source filtering preserves input and test identity

CLIとDesktopのNix source filteringは、packageのビルド・既存検証・sidecarの必要入力を明示し、現行Cargo.lock、独立Desktop lock、vendor integrity、既存テストおよび対応OSを維持しなければならない (MUST)。未確認の依存を非関連扱いして削除してはならない (MUST NOT)。

#### Scenario: ビルドに無関係な文書が変更される
- **WHEN** 参照棚卸しで非関連と確認された文書だけが変更される
- **THEN** 候補の対象packageのsource identityおよびderivation identityが変わらないことを確認する
- **AND** identity一致を既存CIまたはruntime検証の省略根拠にしない

#### Scenario: 必須入力が変更または欠落する
- **WHEN** lock、manifest、Rust source、Tauri asset、実際のworkflow/manifest fixture、sidecar入力などが変更または欠落する
- **THEN** 該当するビルド/検証identityの変化または非成功を検証する
- **AND** テストの削除、fixtureの偽装、locked検証の解除で成功に置換しない

#### Scenario: CLIとDesktopの依存関係
- **WHEN** CLI packageまたはcoreを変更してDesktopをビルドする
- **THEN** 独立Desktop lockと同一sourceから構築されるCLI sidecarの対応を検証する
- **AND** 旧sidecarや別SHAの成果物を暗黙利用しない

### Requirement: Source filtering candidate evidence and adoption

source filtering候補は現行full sourceをbaseline/rollbackとし、#342およびnix-tooling-adoptionの同条件比較、negative test、既存CI非回帰、予算・停止条件を満たしてから採用しなければならない (MUST)。評価成功のみでnative build成功またはCI全体の高速化完了と判定してはならない (MUST NOT)。

#### Scenario: 比較条件が不十分
- **WHEN** 必要入力が不明、実build未確認、同条件成功runが10件未満または予算未承認
- **THEN** 探索・Deferと未確認事項を記録する
- **AND** 現行package・required CIを変更しない

#### Scenario: 候補が既存チェックを破壊する
- **WHEN** sandbox test、Tauri package/sidecar、配布検証または既存OSのいずれかが退行する
- **THEN** 採用を保留し、現行sourceへ戻す
