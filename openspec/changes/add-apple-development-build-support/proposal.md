# Change: Apple開発環境と署名不要のビルド検証を整備する

## Why
現行SchneeForgeはmacOS CLI/DMG・Xcode 26.3/26.6の検証を持つが、FlutterテンプレートはFlutter/Dart/JDKのみで、iOS SDK、Simulator、SwiftPM、Xcode選択、Apple向け開発環境の受入を定義していない。AI並行開発でのホスト設定衝突とCIのmacOS待機・重複ビルドも課題である。

## What Changes
- 本change A01の実装受入は読み取り専用Apple toolchain診断・プロジェクト単位Xcode選択のみ。既存Toolchain resolverの契約を保持する。
- P0 A02（Swift/iOS/Flutter）、P1 A03（Simulator/独立canary）、P1/P2 A04/A05/A06/A07（cache、AI連携、Xcode移行、remote build）は別changeへ分離する。
- P0〜P2の全体ロードマップはdesignの責務表に保持する。#340/#342/#343/#324と後続CI changeは個別に受入・archiveする。本changeの完了はそれらを待たない。
- このPRは相互依存するApple開発支援の設計分割のみ。各changeは個別承認・独立実装PR・独立archiveを必要とし、一括承認・一括採用を意味しない。

## Non-goals
Apple Developer Program加入、開発者証明書、Provisioning Profile、Apple ID/App Store Connect資格情報、署名付きIPA、TestFlight、App Store配布、物理iOS端末インストール・起動は対象外。Simulatorのローカルad-hoc署名等、OS/toolchainが必要とする無資格情報の処理と、Apple Developer署名を区別する。既存SchneeForge macOS DMG配布契約は変更しない。Apple SDK/Xcode/Simulator runtimeの再配布、ライセンス回避、Linux/WSL上のiOS native build、Apple製品自体のNix管理化、既存required gateの緩和も対象外。

## Impact
- 新capability: apple-development-environment
- development-workflowへのcanary契約は独立 add-apple-simulator-ci change が所有する。
- 将来の実装候補: crates/core のtoolchain診断、CLI/GUI adapter、modules/flake-parts/devshells.nix、templates、tests/fixtures、scripts/ci、独立workflow、運用ガイド。
- #332の採用ポリシー（canonical nix-tooling-adoption）、#342 計測、#343 Nix署名付きcache、#340 uv、#324 Linux CI と連携。Nix cache署名はApple Developer署名とは別で、既存の信頼境界を維持する。
- このPRは設計のみ。strict validation・レビュー・proposal承認を経て独立実装PRへ進む。OSSの個別採用、課金、外部サービスへの書込み、ホスト変更は承認しない。
