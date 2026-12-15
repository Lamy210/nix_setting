# Design: source identity と検証境界

## D1. 確認済みの依存

基準 develop e9a9cb21806084beab475b359b258b0ac517ac24。現行CLI/desktopとも src = ../..。Desktopは独立Cargo.lock、root workspaceのcore path dependency、固定git vendor hash、Nix CLI sidecarを持つ。CLIのsandbox checkは debug profile と隔離HOMEを利用する。

| 入力 | 確認根拠 |
|---|---|
| root Cargo.toml/Cargo.lock、crates/ | workspace |
| apps/desktop/src-tauri/build.rs | crates/core/tests/desktop_build_script_path_env.rs の include_str! |
| .github/workflows/check.yml と pr-close-cancel.yml | crates/core/tests/pr_close_ci_contract.rs が実ファイルを読む |
| bootstrap-manifest.toml | crates/cli/tests/cli.rs の Managed Nix preflight |
| apps/desktop/dist, src-tauri/icons, capabilities, tauri.conf.json, Cargo.lock | Tauri package/独立lock |
| schneeforge.toml、flake.nix/lock、defaults、profiles等 | 実テスト/manifest/参照の棚卸しが必要。未確認は除外しない |

上記は完全な依存一覧ではない。docs/openspecも実参照がないことを確認してから負例とする。パスだけの推測で削除しない。

## D2. 選択肢

A: 現行full source（baseline/rollback）。
B: 保守的なlib.fileset allowlist、CLI/desktopで必要な検証ファイルも保持（第一候補）。実際のRust source・テスト・manifest・必要fixture/設定/スクリプトとNixからの参照を追跡。明示的な入力がない場合は評価失敗、未確定ファイルの除外はしない。
C: build-only sourceとtest-inclusive sourceを独立derivationに分ける（後続比較）。テストで作られたbinaryと出荷binaryのsource/lock/profile/features/toolchainの対応を証明し、既存sandbox checkの削除・弱体化を禁止。対応が不明ならB/Aを維持。
D: Crane等はC05の別change/Gate 0。source filteringの効果と混ぜない。

lib.filesetの具体APIは固定nixpkgsで検証。変更対象と同じ参照範囲、symlink、実行権限、generated source、git metadata、Cargo build.rs、include_str!/include_bytes!、runtime fixtureを監査する。生成物や秘密を無条件に取り込まない。source filteringは機密情報境界の代替ではない。

## D3. 非回帰と証拠

同一workload/lock/system/runner/toolchain/cache条件で baseline・候補harness SHAを記録し、CLI/desktopのsource NAR identityとdrvPath、ビルド/test件数、成功/失敗、sidecar SHA/機能を確認する。
- 非関連docs/openspec変更の前後で、対象packageのsource/derivationが同一であることを候補条件とする。ただし実参照があればそのファイルは非関連扱いしない。
- root/desktop lock、Cargo manifest、CLI/core source、Tauri build.rs/config/dist/icons/capabilities、実際のworkflow/manifest fixtureの変更が該当する検証/ビルドidentityに反映されることを確認する。CLI変更がdesktop sidecar依存に伝播することを確認する。
- 隔離したcheckoutで必須fixtureを意図的に欠落させ、既存checkが失敗することを実証する。fixtureをmockで置換して成功させない。既存testの削除、doCheck=false、--locked解除は禁止。
- 現行Cargo release/CLI sandbox/desktop compile/full package/sidecar、macOS15/26、Windows、Linux x64/ARM64、Managed Nix、release artifact/CodeQLを維持。候補の評価のみをnative successとしない。
- Nix store identity一致はcache hit・実行互換・artifact provenanceの証明ではない。

## D4. 計測・採否

#342/#332とcanonical nix-tooling-adoptionの契約を継承。既存required gate 25%以上短縮・applicable runner guard +20%以内は全体判定であり、source filtering単独の達成とはしない。正式比較は同条件各10成功run以上、cold/warm・全試行結果・runner秒・転送量・費用/unknownを記録。予備計測のみなら探索。追加runner/サービス・費用は事前の上限/停止条件承認まで開始しない。採否は独立レビューと非回帰の後に別PRで決定。

## D5. Migration / rollback

1. 提案strict review/approvalと既存仕様の整合確認。
2. 依存棚卸し・候補harness/fixtureを別PRで実装。Aを既定のまま維持。
3. 承認済み隔離環境で同一workload比較、負例と既存CIを確認。
4. 採用時のみ別PRでpackage source変更。失敗/unknownなら現行srcへ戻し、既存gateを維持。採用/Deferの証拠を記録した後、別archive PRでcanonical同期。

実Nix、全参照ファイルの棚卸し、候補の実build、費用・採用効果は未確認。
