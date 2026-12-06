# Tasks (proposal; all unchecked)

## 0. Approval
- [ ] 0.1 個別・全体OpenSpec strict、既存spec/active PR重複、設計レビューと明示承認を確認。
- [ ] 0.2 #332 canonical policyに従い各OSSの固定版・ライセンス・保守・脆弱性・権限・費用・停止条件を記録。実行環境と予算の承認を得る。

## 1. P0 Apple開発環境
- [ ] 1.1 CoreのApple toolchain診断とJSON/human結果、CLI/GUI adapterの契約を実装する（A01）。missing/mismatch/unsupported/timeout/曖昧候補/ログマスクをfixtureで検証。
- [ ] 1.2 明示Xcode pin・process-local DEVELOPER_DIR、並行2プロジェクト・global設定不変・誤pin fail-closedを検証。xcodes候補は個別Gate 0。
- [ ] 1.3 SwiftPM/iOS独立fixture・devShellと既存Flutter Darwin opt-inを作成（A02）。root無しコピー・独立lock・Linux/WSL共通shell非回帰。
- [ ] 1.4 macOS nativeでSimulator build・iphoneos未署名compile/link、Flutter native plugin/SwiftPM、必要時CocoaPods経路を検証。実機/IPA/配布は非対象。
- [ ] 1.5 対象範囲・不足SDK/runtime・修復案・導入/rollbackガイド、既存CI/DMG非回帰を記録。

## 2. P1 Apple native検証
- [ ] 2.1 Simulator専用UDID/lease/boot timeout/cleanup、Swift/iOS/Flutter fixture test実件数とxcresult、missing runtime/zero tests/timeout負例（A03）。
- [ ] 2.2 独立non-required canary、明示Xcode/SDK/runtime診断、read-only token/非署名、preview分離。既存required・releaseを変更しない。
- [ ] 2.3 build-for-testing/test-without-buildingの互換性、成果物digest、別toolchain拒否を検証。
- [ ] 2.4 標準依存cache・Compilation Cache・DerivedData比較とcold/warm evidence、破損・miss・権限・rollback（A04、個別change）。
- [ ] 2.5 Xcode 27系移行を別changeで比較。既存26.3/26.6・DMG契約を維持し、自動移行しない。
- [ ] 2.6 MCP/ログ・lint/format候補の個別Gate 0、標準CLI同等性と権限拒否、専用Simulator/作業ディレクトリ（A05）。

## 3. P2 Apple拡張
- [ ] 3.1 Tuist/XcodeGen等の独立PoC、共有cacheのライセンス/費用/信頼境界、標準方式との差分（A06）。
- [ ] 3.2 macOS SwiftUI/React Native/Tauri mobile/Flutter Android等を個別に要件・独立lock・対応OS評価。全候補を無条件に製品化しない。
- [ ] 3.3 複数Mac remote build/testの隔離・認証・lease・cleanup・DR・fallbackを承認済み環境で評価（A07）。外部PR/署名/配布なし。

## 4. CI横断ロードマップ（本changeから独立）
- [ ] 4.1 C01–C04: #342/#340/#343を個別に進行、source filteringの新規changeを作成し責務を記録。
- [ ] 4.2 C05–C08: Crane/sccache/rust-cache、artifact共有、#324/BuildKit、admission/queue replayの個別change・採否を追跡。
- [ ] 4.3 C09–C11: 並列評価/nextest、既存act・自前builder、CI dashboard/SchneeEngineering連携を個別評価。
- [ ] 4.4 横断項目の依存/PR/decisionを追跡し、未承認・未実施を完了扱いしない。C系の実装受入・archiveは各changeの責務。

## 5. Verification / integration
- [ ] 5.1 固定条件・10成功以上/条件・全失敗記録、既存guard、予算、Go/No-Go/Deferをレビュー。Apple個別目標は承認後確定。
- [ ] 5.2 最新HEAD strict・既存全CI/CodeQL・対象native実測・negative tests・rollbackを確認。独立人間レビューと保護要件を確認。
- [ ] 5.3 承認済み機能のみtopic PRで統合。P1/P2個別PoCは後続changeへ分離し、未実施/不採用を明記。本changeの受入範囲をレビューで確定する。
- [ ] 5.4 実装受入完了後、別archive PRでcanonical spec同期。Apple Developer署名、IPA、TestFlight、App Store配布は全段階で対象外。
