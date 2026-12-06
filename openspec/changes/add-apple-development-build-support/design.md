# Design: Apple開発環境・CI最適化ロードマップ

## Context / baseline
- develop 8d4133d0f081bbb066a989f14805dcb098b1db37。modules/flake-parts/packages.nix はCLI/Desktopとも src = ../..、別Cargo.lock、同一ソースCLI sidecar。templates/flutter/flake.nix はflutter/dart/jdk。devShellsにSwift/iOS専用定義なし。
- 現行stableはmacos-15/Xcode 26.3、macos-26/Xcode 26.6、release-artifact-checkは後者。xcode-27 preview canaryは独立。既存pinを自動更新しない。runner image、Xcode build番号、SDK/runtimeの現物確認が必要。
- 2026-12-06 check workflow: develop run 47658209997 55.6分/runner 252.7分、#328 run 47658322115 96.6分/257.0分、#345 run 47658335530 120.9分/259.2分、#299 run 47658373087 124.9分/306.4分。既知7 context終了とci-required candidateは別。保護詳細API取得不能のため正式server-required baselineは未確認。#328/#358のmacOS 3 jobで35 drv/415取得path一致。uvはroot/template別drv。性能値は探索であり新機能の実測ではない。

## Scope and lifecycle (2026-12-07 review)
A01のみ本changeのnormative delta/tasks。A02/A03は独立change、A04/A05/A06/A07は評価契約changeを親とし各OSS・stable pin移行・外部サービスを別承認。D2–D7は横断ロードマップであり、A01のarchive条件ではない。下流の完了・No-Go・Deferを親の実装完了と混同しない。個別changeは先行capabilityがcanonical specに同期されるまで依存実装を開始しない。#342/#343/#340は独立、C系は既存PRまたは後続change。Apple Developer署名と配布は全change非対象。

## D1: 管理と実行の責務
Nixは補助ツール、独立lock、テンプレート、検証ハーネスを管理。Apple提供Xcode.app、SDK、Simulator runtime、OSサービスはmacOSネイティブに残す。XcodeやSDK/runtimesのstore/cacheへの複製・再配布は禁止。既存Toolchainの絶対パス・Core唯一の実ロジックを尊重し、CLI/GUIはthin adapter。macOS ARM64のみ初期native対象。Linux/WSLはunsupportedを明示、共通Swift/Dart検証とApple native検証を混同しない。
選択順は明示project指定 > 呼出単位の明示override > 検証済みhost default（明示pinが無い場合のみ）。複数の明示値が矛盾するときは失敗し、優先順位で握り潰さない。既存nix/git/brewのToolResolver探索順序は変更せず、Apple固有の選択結果をCoreの別型で返す。最初のA01はCLI診断のみ必須、GUIは別adapter変更。不一致・欠損・曖昧な候補はfail-closed、暗黙fallbackなし。子プロセスだけDEVELOPER_DIRを設定、global xcode-select、sudo、license acceptance、first launch、SDK downloadはdoctorが実行しない。必要操作を説明し、別承認のinteractive手順へ。xcodesは候補、標準検出・手動導入をbaselineとし、Apple認証情報の保存/入力自動化は非対象。診断はOS/arch、Xcode path/version/build、Swift、iphoneos/iphonesimulator SDK、runtime/device availability、license/first-launch状態、容量をbounded timeout/出力で取得。結果はavailable/missing/mismatch/unsupported/unknown、human/JSON出力。path/ログの個人情報をマスク。Xcodeのglobal変更を伴わない2プロジェクト同時実行を検証。

## D2: テンプレートとビルド契約
P0はSwiftPM standalone、最小SwiftUI iOS fixture、既存FlutterテンプレートのDarwin opt-in。独立ディレクトリへコピーしてもroot repo不要、lock固定、Flutter/Dartを互換組合せで選択（FVMは重複管理なら不採用）。FlutterはSwiftPM優先候補、CocoaPodsが必要な既存pluginはPodfile.lock/Gemfile.lockの別経路で検証。XcodeGenは新規fixture生成候補、既存projectを勝手に変換しない。
Linux/WSLのFlutter/Swift共通shellを退行させない。iOS fixtureは外部アカウント不要、network/secretなしで可能な単体テストを持つ。SDK deployment targetとSDK versionを独立管理。xcodebuild -showBuildSettings/-list等の観測でscheme/destinationを確認。Simulator用buildとiphoneos向けCODE_SIGNING_ALLOWED=NOのcompile/linkを分離し、後者は実機起動・配布可能な成果物ではない。署名が必須なtarget/pluginはunsupportedまたはfailed、署名を偽装しない。SimulatorのOS標準ad-hoc署名は許容するが、Apple Developer証明書やprofileは要求しない。Flutterはflutter build ios --simulator / --no-codesign相当を固定versionで検証、実際のCLI互換性未確認。
P2候補: macOS SwiftUI、React Native、Tauri mobile、Flutter Android/mobile分離。既存テンプレート利用者を移行させず、各独立changeで必要性・ライセンス・lock・runtimeを検証。

## D3: Simulator / CI
別workflow apple-development-canary（候補名）、初期workflow_dispatchと関連変更限定のnon-required検証。scheduled追加は負荷評価後。GitHub-hosted ephemeral native ARM64、contents:read、persist-credentials:false、timeout、非権限。macOS 15/26の明示Xcode pinでcompile、current stableでboot/test、previewは別canary。runtimeが無い場合はunknown/failed/unsupportedを証跡化し、PASSにしない。必要なruntimeのダウンロードは許可済みrunner・容量・時間上限のみ。CI fixtureに秘密情報を持たせない。
simctl JSONからavailable runtime/deviceを解決、専用UDIDを作成/lease、bootstatus timeout、固有DerivedData/SwiftPM scratch/xcresult、並行数上限、対象UDIDだけshutdown/delete、finally cleanup。既存Simulatorをerase/killしない。build-for-testing/test-without-buildingは同じSDK/arch/config/toolchainの成果物に限定し、xctestrun・SHA・実行件数を検証。zero tests/missing xcresult/timeoutは非成功。UIテストはfixtureの起動と最低1 assertion。物理iOSは非対象。既存required7、ci-required、macOS matrix、CodeQL、DMGを維持し、canaryを成功の代替にしない。

## D4: Appleビルド高速化
比較順: 標準xcodebuild baseline → SwiftPM/pub依存cache → Xcode標準Compilation Cache → bounded DerivedData → Tuist共有cache。変更は一因子ずつ、Xcode build/SDK/arch/target/config/flags/lock/harnessを識別。cache key不一致、missing/corrupt、異なるSDK、untrusted PRのwrite、秘密情報を負例で検証。Apple SDK/runtime、Keychain、provisioning、Apple ID、未許諾第三者成果物をcacheしない。公開/共有前にライセンス確認。ローカルcoldは専用ディレクトリのみ消去、共有store/ユーザーDerivedDataは削除しない。
Xcode 27系は候補。Apple公式Xcode supportとGitHub runner-imagesの提供状況、実際のversion/build/runtime、Flutter互換性、現行CLI/DMGとnative testsを比較し、別OpenSpecでstable移行を承認。preview失敗は既存stable gateに伝播させない。
AI連携: MobileBuildMCP等は固定版・ライセンス・tool capabilityを審査。標準xcodebuild/simctl CLIをbaseline。専用workspace/Simulator lease・allowlist・timeout・出力制限、任意shell/host書込み/Apple login/署名/配布を禁止。MCP未使用でも同一検証を再現できること。別changeで採用判断。
P2 remote Mac: 自分の信頼済みcheckoutのみ、VM/専用runner、実行権限と内部ネットワーク隔離、ジョブ単位cleanup、認証/host key pin、監視、fallback。Public fork PRを永続runnerに直接実行させない。Appleの仮想化/配布条件を確認。Linux builderはiOS native代替ではない。費用・容量・Appleハードウェア要件未確認、外部サービス契約なし。

## D5: P0–P2統合ロードマップと責務（独立実装changeを作る）
| ID | 優先 | 責務 / 既存参照 | 予備PoCと採用判断 |
| --- | --- | --- | --- |
| C01 | P0 | #342 計測契約・report-workflow-timings.py | run/attempt/context/App ID、gate/aggregate/runner sum、欠損/失敗を分離 |
| C02 | P0 | 新規source-filtering change | lib.fileset、CLI/GUI/lock/fixture正例とdocs/openspec負例、drv差分、offline/sidecar |
| C03 | P0 | #340 uv診断 | 標準Nixから開始、nix-diffは個別Gate 0。独立template・pin/実体差分、20%合計中央値短縮 |
| C04 | P0 | #343 signed Nix cache | A file署名→B fresh consumer→C R2承認→D性能。cache-nix-action/Cachix/Attic/Harmonia/niks3/ncpsは個別比較。Apple署名と別 |
| A01 | P0 | 本change Apple doctor/選択 | 誤pin/SDK欠損/非Darwin/timeout/同時実行、global state不変 |
| A02 | P0 | add-apple-mobile-devshells | 独立lock、native unsigned compile、共通shell非回帰 |
| C05 | P1 | 新規Rust build change | Crane CLI→Desktop別lock、buildRustPackage baseline、sccache/rust-cache別因子、musl/sidecar/fixture非回帰 |
| C06 | P1 | 新規artifact reuse change（#345/#324依存） | 同一SHA/toolchain/flags、hash、転送と待機、untrusted artifactの昇格禁止 |
| C07 | P1 | #324残範囲＋新規BuildKit change | APT廃止済み部分除外、Docker実体/ネットワーク/キャッシュ破損比較 |
| C08 | P1 | 新規CI admission change | 履歴replay、P0優先・aging・starvation、PR投入制御。既存required trigger/skipは変更しない |
| A03 | P1 | add-apple-simulator-ci | boot/test実件数・cleanup・missing runtime・timeout |
| A04 | P1 | evaluate-apple-build-acceleration（個別change） | 標準機能先行、cache miss/破損、stable移行は別change |
| A05 | P1 | evaluate-apple-build-acceleration（個別change） MobileBuildMCP/xcbeautify/SwiftLint/SwiftFormat候補 | pin・権限・CLI同等、ログ整形でexit codeを失わない |
| C09 | P2 | nix-fast-build/nix-eval-jobs/nextest | 個別Gate 0、対象属性/テスト被覆同等、並列化のrunner guard |
| C10 | P2 | 自前Linux builder・act/odu/Vira等 | actは既存devShell、native Apple代替不可。trust/費用/隔離/実測 |
| C11 | P2 | CI dashboard/SchneeEngineering連携 | read-only API/JSON、queue simulation、権限分離・監査 |
| A06 | P2 | evaluate-apple-build-acceleration Tuist/XcodeGen/追加template個別評価 | 標準経路と比較、OSS/hosted機能を区別、ライセンス/費用/移行負担 |
| A07 | P2 | evaluate-apple-build-acceleration 複数Mac remote build/test | 信頼済み・隔離環境・lease/失効・fallback、Apple署名なし |

C系はこのPRで実装や既存change承認を行わない。個別OSSはcanonical nix-tooling-adoptionのGate 0/個別change/採用再審査を必須とし、上記は候補・依存表。Apple Developer署名・配布はP2からも除外。P0のNode #299、Managed Nix #347、RC.8 #271を阻害しない。#342/#343/#340は未承認Draftのまま独立審査。Source filteringはCLIに実際のテストfixture/manifest/build.rs等を含め、Desktopはdist/icons/tauri config/CLI依存を保持し、入力欠落をnegative testで検出。

## D6: 計測・受入・予算
既存nix-tooling-adoption、development-workflowを継承。予備1–3回は探索のみ、正式比較は同一workload/lock/harness/runner/Xcode/SDK/runtime/attempt/cold-warmで各条件10成功以上。失敗・取消・skip・unknownも全試行に記録。queue（created→startedはscheduling含む）、実行時間、既知required gate、集約候補、runner sum、CPU/RSS/disk/cache transfer、実費、test countを分離。p50/p95はrun単位から算出。cache hitは実ログで確認。保護設定不明なら正式required gate判定保留。
既存critical-path 25%以上短縮、適用されるrunner guard +20%以内を維持。#342全体guardは承認待ち、#340 uv個別20%を別評価。Apple個別の探索目標はwarm compile 25%以上短縮、同等test count、p95悪化なし（仮説、承認後に確定）。全体改善と個別PoC成功を混同しない。性能不足でも機能受入とは分離し、最適化完了とはしない。追加費用初期0円を提案、外部ストレージ/paid runner/追加Mac/外部転送・追加計測runは予算、回数、停止条件を別承認。無料枠を保証しない。予算超過/未承認/実機不足はDefer。実験ごとの原ログdigestと独立review記録、秘密情報を保存しない。実機未確認をCI成功で置換しない。

## D7: 運用・復旧
ログはstage/result/timeout/runner identity/cache provenance/テスト数を構造化。監視はqueue p95、runner時間、disk/cache bytes、失敗/timeout、費用。キャッシュ破損・不正は隔離・通知し、通常miss/outageのみ許可済みcold経路へfallback。鍵失効は既取得物の隔離/再ビルドも必要。端末/Simulator leaseは期限とcleanup、失敗時は該当環境隔離、ホスト全体を破壊しない。設定/テンプレートはopt-in、rollbackは各PR revert・旧lock/旧pin/旧workflow復帰・専用cache削除。既存ユーザーデータを削除しない。DRは再構築可能な固定lock・設定・証跡を維持し、外部cacheを唯一の成果物保管先にしない。

## Open questions
対象Xcode/SDK/runtimeとFlutter/SwiftPM互換、各OSSの固定版/ライセンス/脆弱性、remote Mac可否、実測性能と予算、実機受入責任者は未確認。参考一次情報: https://developer.apple.com/support/xcode/ ; https://developer.apple.com/documentation/xcode ; https://docs.flutter.dev/platform-integration/ios/setup ; https://docs.flutter.dev/packages-and-plugins/swift-package-manager ; https://github.com/actions/runner-images ; https://github.com/XcodesOrg/xcodes ; https://github.com/getsentry/MobileBuildMCP ; https://github.com/tuist/tuist 。固定版と適用範囲は各Gate 0で再確認する。
