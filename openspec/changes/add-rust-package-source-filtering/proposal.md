# Change: Rust CLI / Desktop のNix source filtering

## Why

現行の `modules/flake-parts/packages.nix` は両packageとも `src = ../..`。無関係なドキュメント等の変更がソースidentityを変え、ビルド再利用を阻害する可能性がある。2026-12-09 develop run 48342610013 の rust-build-smoke は24.1分（探索値）。同じCI内のCargo CLIとNix packageは別経路であり、どちらも維持する。

## What Changes

- 標準nixpkgs lib.filesetを第一候補として、CLI/desktopの必要入力と検証入力を棚卸しする。
- 現在のテストが実際に参照するworkflow、Desktop build.rs、bootstrap-manifest等を保持した隔離候補を作る。検証範囲の縮小は禁止。
- build-onlyとtest-inclusive sourceの分離は、既存check同等性と同一成果物の対応が成立する場合のみ後段で評価する。
- #342の計測、#343のキャッシュ、#340のuv比較、#359 C02/C05との責務を分ける。

## Impact

- Affected spec: development-workflow（ADDED）
- Candidate files: modules/flake-parts/packages.nix、限定診断/fixture、docs/testing。
- Non-goals: 本提案での製品package変更、必須CIのskip、Cargo.lock変更、Crane/新OSS採用、外部cache書込み、release配布、追加費用。まず提案レビュー、実装/計測は別PR。
