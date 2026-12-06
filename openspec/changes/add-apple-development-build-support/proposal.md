# Change: Apple開発環境と署名不要のビルド検証を整備する

## Why
現行SchneeForgeはmacOS CLI/DMG・Xcode 26.3/26.6の検証を持つが、FlutterテンプレートはFlutter/Dart/JDKのみで、iOS SDK、Simulator、SwiftPM、Xcode選択、Apple向け開発環境の受入を定義していない。AI並行開発でのホスト設定衝突とCIのmacOS待機・重複ビルドも課題である。

## What Changes
- P0: 読み取り専用Apple toolchain診断、プロジェクト単位のXcode選択、Swift/iOS/Flutterの独立テンプレートと署名不要のビルド契約を提案する。
- P1: Simulator受入、Apple native CI canary、標準Compilation Cache、依存キャッシュ、MobileBuildMCP等の隔離PoC、Xcode 27系移行評価を提案する。
- P2: Tuist等の共有キャッシュ、複数Mac remote build/test、追加テンプレートを条件付き評価する。署名・配布は含めない。
- CI全体のP0–P2改善はdesignの責務表で既存#340/#342/#343/#324と独立の後続changeに割り当て、重複実装しない。

## Non-goals
Apple Developer Program加入、開発者証明書、Provisioning Profile、Apple ID/App Store Connect資格情報、署名付きIPA、TestFlight、App Store配布、物理iOS端末インストール・起動は対象外。Simulatorのローカルad-hoc署名等、OS/toolchainが必要とする無資格情報の処理と、Apple Developer署名を区別する。既存SchneeForge macOS DMG配布契約は変更しない。Apple SDK/Xcode/Simulator runtimeの再配布、ライセンス回避、Linux/WSL上のiOS native build、Apple製品自体のNix管理化、既存required gateの緩和も対象外。

## Impact
- 新capability: apple-development-environment
- development-workflowへの独立canary契約追加（既存stable/required/release要件を変更しない）
- 将来の実装候補: crates/core のtoolchain診断、CLI/GUI adapter、modules/flake-parts/devshells.nix、templates、tests/fixtures、scripts/ci、独立workflow、運用ガイド。
- #332の採用ポリシー（canonical nix-tooling-adoption）、#342 計測、#343 Nix署名付きcache、#340 uv、#324 Linux CI と連携。Nix cache署名はApple Developer署名とは別で、既存の信頼境界を維持する。
- このPRは設計のみ。strict validation・レビュー・proposal承認を経て独立実装PRへ進む。OSSの個別採用、課金、外部サービスへの書込み、ホスト変更は承認しない。
