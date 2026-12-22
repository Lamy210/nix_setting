# STATUS（セッション引き継ぎ用）

現在の開発状態・既知のデグレ・機能漏れ・次の作業をまとめる。セッションを切り替えても、ここを読めば再開できる。

最終更新: 2026-12-14

## 2026-12-14: PR棚卸し・最新CIとマージ条件の再確認

- develop `08dfe06bbd3c209d1a33d8bd35fe617972330701`、main `f6a1f338`、最新公開 v0.2.0-rc.7。developの通常CI [48534332720](https://github.com/Lamy210/nix_setting/actions/runs/48534332720)、Windows WSL2/macOS Preview canary、定期CI成功。Open PR 18（通常7/Draft11）、Issue 19、active OpenSpec change 10（archive除外）。
- 最新HEADチェック: #370 30/30（clean）、#363 30/30、#358 30/30、#347 31/31（競合）、#345 33/33、#329 29/29（競合）、#328 31/31、#324 30/30、#299 31/31、#278 32/32、#257 4/4（通常CI未確認）。Draftの独立受入条件を維持。#370は合成source identityのみ、symlink leaf/ancestor・.git root等の負例、全参照棚卸し、候補drvPath/sidecar、提案承認・計測は未完。
- 通常PR: #362/#339 はSHA許可リスト不一致でlint/bootstrap-test/ci-required failure、#361 は8 failure、#315 は3 failure、#353 はdevshell-smoke failure。#360 は26 success/CodeQL neutral、developより7 commits behind。Desktop lockの変更は最新developの変更パスと非重複、minisign-verify等の推移依存・署名拒否・vendor/sidecar検証が必要。PRへDependabot rebase依頼を記録。#290 は22 success/CodeQL neutralだが両lock未整合の既存指摘が残る。通常PR全件behind。
- [#240](https://github.com/Lamy210/nix_setting/issues/240) の最新失敗 [49160937628](https://github.com/Lamy210/nix_setting/actions/runs/49160937628/job/151229421702) は既存更新branchを `79226f5` に更新後、Actions PR作成禁止。既存Draft #257が同じbranchを参照（ahead1/behind0、flake.lockのみ）。重複PR作成なし。#257/#240へ最新証跡を記録済み。
- 次: #360再同期後の全CI/CodeQL/署名検証、#370合成負例と提案承認、#363/#345非配布受入、#324→#328→#329の順序でvendor/両lockを検証。#299/#275 Node security、#347/#256 Managed Nix、#271 RC.8 の硬いゲートは維持。#278実Mac A–J、#257三shell比較も残存。
- 保護詳細API HTTP403、専用memory MCP・ローカルRust/Nix/Xcode/OpenSpec実行なし。今回はPRレビュー/コメントと状態更新のみ。製品コード・release・権限・保護・runner/課金設定の変更なし。既存Draft解除・マージなし。

## 2026-12-07: Apple設計の責務分割・CI受入再確認

- #359 旧HEAD 7187880e は通常CI/CodeQL含む30/30、指定App既知必須7/7、OpenSpec strict 14/14。新HEADは別途検証。A01 toolchainのみ親changeの受入対象、A02 mobile devshell、A03 Simulator CI、A04–A07評価契約を独立change化。個別OSS・P2候補は別承認、Apple Developer署名・配布なし。C系は既存/後続独立PR。
- #358 最新HEAD 9024b241 31/31、既知必須7/7、UI behavior PASS、upload digest/metadata一致、behind0、レビュー0。実機・独立レビュー未達、保護詳細API403。マージ条件を緩和しない。
- 設計修正のみ。製品実装、課金、ホスト変更、署名、CI/lock/保護設定変更なし。新HEAD strict・既存CIと各change承認を確認する。

## 2026-12-07: Apple開発環境・署名不要CIのP0–P2提案

- develop 8d4133d0 の実装・CI・既存OpenSpecを確認。新規 `add-apple-development-build-support` にXcode診断/プロセス単位選択、Swift/iOS/Flutter、Simulator、Apple cache、AI連携、Xcode 27評価、remote MacとCI横断C01–C11の責務を定義。Apple Developer証明書・profile・署名付きIPA・TestFlight・App Store配布・物理iOS実機受入は非対象。Nix cache署名・既存DMG契約は維持。
- #332マージ済みの採用ポリシーを継承。#342/#343/#340は独立Draft、#324未統合部分と新規CI changeを分離。P0のNode #299、Managed Nix #347、RC.8 #271を阻害しない。
- 設計のみ、全tasks未完了。GitHub APIで静的確認、ローカルOpenSpec/Nix/Xcode/iOS実行・独立レビュー未実施。strict/既存CI・proposal承認後に独立実装。保護設定、lock、CI、製品、署名、外部cache、課金変更なし。


## 2026-12-06 夜: Ready排他統合・読取応答順序の修正候補

- #356マージ後通常CI/macOS Preview/Windows WSL2 3 workflow成功。#357 HEAD `10efc7fd` 全31/31、既知必須7/7、CodeQL、UI behavior PASS、48画像比較差分0、artifact metadata/upload digest一致、behind0・未解決thread0。通常squash merge `8d4133d0f081bbb066a989f14805dcb098b1db37`。実機・画像ZIP再取得・独立人間レビュー未実施。
- #328 `c84ee322`、#345 `58fa72bd`、#299 `a17af159` を最新developへ非force同期。各候補の変更blob/modeを保持、変更パス重複なし。新HEAD CIと個別受入は未確認。#347はDesktop lock/STATUSの重複あり、手動再解決が必要。
- Dashboard/status/profile/updater capability の読取レスポンスに世代番号を導入する修正候補。古い成功/失敗で新表示やcapabilityが戻ることを防ぐ。回帰fixture追加、最新CI未確認。保護設定・Core・実機・公開変更なし。

## 2026-12-06: source wizard統合・Ready操作排他の修正候補

- #356 HEAD `ae177deb` 全31/31、既知必須7/7、CodeQL 3構成、behind 0・未解決thread 0、[UI実ログ](https://github.com/Lamy210/nix_setting/actions/runs/47253728343/job/144775787451) behavior PASS・画像artifact metadataのSHA256一致を確認。通常squash merge `d0578e65d65eb1ee77c18b89f17549d04d764ea7`。マージ後CIは観測時点で進行中。実機受入はRC.8の独立ゲートとして維持。
- Ready画面の操作が個別ボタンのみを無効化し、別操作やprofile取得後の再有効化が可能な問題を確認。既存gui-operationsのRunning契約を満たす共通UIロック、状態に応じたボタン回復、IPC失敗と二重dispatchのPlaywright回帰候補を追加。Core/process lock・権限・updater設定・リリースは変更しない。最新CI・実機未確認、Draftで検証する。
- #328 31/31、#347 30/30、#345 32/32は旧develop基準、個別受入と最新develop同期が残る。#353 CodeQL neutral、#339/#315 CI failure。保護詳細API 403、独立人間レビュー・ローカルRust/Nix/Playwright未実施。

## 2026-12-04: Dashboard統合・後続候補同期

- #354 マージ後develop `3f4ad9e` の通常CI [47173434197](https://github.com/Lamy210/nix_setting/actions/runs/47173434197)、macOS Preview/Windows WSL2 canary成功。
- #355 HEAD `9eff6a3f` 全31/31・必須7/7（App15368）・CodeQL 3構成成功、behind0、未解決thread0。[UI実ログ](https://github.com/Lamy210/nix_setting/actions/runs/47174009625/job/144495014681) behavior PASS、比較48組、artifact metadata SHA256確認。画像ZIP再取得・実機・独立人間レビューなし。通常squash merge `96236bc`、マージ後CIは別途確認。
- #356 旧HEAD `828d7fc5` 全31/31成功。source wizardの状態取得失敗・IPC拒否・success=false・多重送信を修正。#355のDashboard差分・テストを保持してnon-force同期 `c4c98ad7`。このSTATUS追記後の最新HEADで再検証するまでDraft。
- #328 旧HEAD `20491ee4` 全31/31成功。Tauri 2.12.7/dirs 7/sha2 0.10.9・0.11.3のDesktop lock三方向統合候補、536 package/1717依存参照の静的解決成功。#355統合後developと差分非重複、候補4 blob/mode保持でnon-force同期 `6f1d4b61`。最新CI・実WSL2/host受入は残存、Draft維持。
- 次: #356/#328の最新CIを確認。Ready画面の操作排他制御（既存gui-operations requirement）、非同期応答順序の回帰を調査する。Node #299、Managed Nix #347、RC.8 #271の既存受入を維持。保護設定・リリース・実機・GHCR公開変更なし。ローカルRust/Nix/Playwright未実行。


## 2026-12-04: PR棚卸しとDashboard誤表示の修正

- #354 HEAD `2fcf8275` の全30/30、必須7/7（App 15368）、CodeQL actions/python/rust成功、behind 0、未解決thread 0。Nix CLI/desktop vendor・実package/sidecarの[実ログ](https://github.com/Lamy210/nix_setting/actions/runs/46558312171/job/142338925025)を確認して通常squash merge `3f4ad9e`。developの[マージ後CI](https://github.com/Lamy210/nix_setting/actions/runs/47173434197)は観測時点で実行中。#344 は唯一の変更blob `fb620fb6` がdevelopと完全一致したため重複close（直接mergeではない）。
- #355: available未取得時の「最新」誤表示とIPC失敗時の前回更新情報残存を静的確認。表示をunknown/更新あり/新規候補なしに分け、Playwright behavior回帰を追加。Draft、最新CI・画像・レビュー未確認。updater設定・Core IPC・実機変更なし。
- #353 はCodeQL neutral、Intel macOS Nix非対応の上流変更あり。#339/#315 はCI失敗、#345/#324/#278/#299 は既存受入未達、#347は実機collector/CLI/WSL2未完、#257はaction_required。#328 はTauri統合後に両lockを再解決し、#329/#290と順序調整。#340/#342/#343 は設計承認前のDraft。保護詳細API 403、独立人間レビューなし、ローカルNix/Rust/Playwright未実行。リリース・GHCR公開・保護設定は変更しない。
- 次: UIのsource初期化IPC例外・多重操作・古い非同期応答の回帰を独立して調査する。既存Coreロック/権限/実機受入は保持。RC.8 #271、Node P0 #275、Managed Nix #256を優先する。

## 2026-11-30: CLI統合・Desktop独立受入

- #350 HEAD `752ea595` 全30/30・必須7/7、実CLI Nix package PASS、通常squash merge `7babf98191860456af9bc7810127935d9dea7f3e`。マージ後[CI](https://github.com/Lamy210/nix_setting/actions/runs/46403501297) 全32/32成功。
- #324 旧HEAD `22757e83` 全30/30、[Desktop full package/sidecar実ログ](https://github.com/Lamy210/nix_setting/actions/runs/46347292764/job/141612490722) でoffline vendor lock一致、完全build、sidecar byte/version一致を確認。#350をnon-force同期 `d8765d82`、差分15→8ファイル。GHCR実digest受入 #325 は未完了。Desktop package修正を独立PRへ切り出して再検証し、GHCR・release/muslの受入を維持する。
- #299 旧HEAD `41d812c0` 全30/30、Linux root/node/devenvとmacOS15/26各3 shellのC++ V8 addon実ロード9/9。#350同期 `726369df`、実機/mise・配布受入は残存。#347も `63995cf4` に同期、collector/CLI/WSL2未完了。
- ローカルNix/Rust/Bats検証未実施。独立PRの最新CIで再確認し、保護・GHCR公開・実機・releaseを変更しない。

## 2026-11-30: Desktop vendorの実証と残存受入

- #346 を通常squash mergeした develop `abdfd156d0a5021960b071d0d1799890b3e6b1a3` はマージ後31/31成功。前段#348も31/31成功。重複#291/#337/#317をcloseし、作業開始時点のOpen PRは15件。
- #324: 旧HEAD `36e147e1` の[実ログ](https://github.com/Lamy210/nix_setting/actions/runs/46262302146/job/141344613519) でDesktop vendorがroot Cargo.lock由来と確定し、固定Git依存のfetchgit hashを実測。Desktop専用cargoLock/個別outputHashes/cargoRoot/buildAndTestSubdirへ移行した `f23c5445` の[実ログ](https://github.com/Lamy210/nix_setting/actions/runs/46273072727/job/141378230614) でDesktop lock一致・空CARGO_HOME・offline locked compile成功。lint成功、全28/30。bootstrap-test Bats #22が旧コマンド文字列を期待して失敗しci-requiredへ波及。検査対象を新コマンドへ同期したHEAD `78c1a5b4616fb70a36629f211d48759d144e1207` のCIは別途確認。full package buildとGHCR実digest受入 (#325) は未確認、Draft維持。
- #347: HEAD `7879d33b3dd60909a650d1720c4d0cba8a507ba1` 全30/30・Core452/452・fmt/clippy成功。root descriptorからのmarker/receipt/ownership一括取得、symlink/権限拒否を追加、OpenSpec 1.1/2.1完了。実行ファイル来歴、mount/ACL、daemon接続、CLI/WSL2は未完了。Phase B未承認。
- #345: HEAD `6c2d411b46d11c1090dc440cdefede59101d3a2f` 全32/32、非release canaryで原本archiveのupload digestとの独立一致、改変コピー拒否、欠落名拒否を実証。上流同SHAのmock test21/21も成功。実サービス破損注入・実配布受入は未実施、#339は採用確定まで保持。
- #299: 最新develop同期HEAD `acd0f5ba8f44b75a2e7a78e8a5e33767eb2a0852` 全30/30成功。実機Node/mise、C++ ABI、配布/RC受入は残存。#328/#329/#344/#290は#324のvendor受入後に各lockを再検証する。
- #257のheadが `ffa9b6e27864cad354a9589748c5dc6b40b56b98` へ変化。従来の検証結果を新HEADへ流用しない。
- ローカルGit以外のRust/Nix/Bats/OpenSpec実行環境なし。GitHub CIログを根拠に判定し、独立承認や実機成功を捏造しない。専用memory MCP未利用。保護/権限/実機/GHCR公開/release変更なし。


## 2026-11-28 夜: OpenSpec archive統合・Managed Nix診断修正

- #323マージ後 develop `088198cea0fb` の全32/32・必須7/7成功を確認。
- #348 最新HEAD `4b87dbfa` の全30/30、必須7/7、OpenSpec strict 13/13（job 140934772312）、CodeQL、behind 0・未解決thread 0を確認し、通常squash merge `c38678ffd42725849a239edb9e33e1ded3e437f5`。個別OSS採用・製品動作変更なし。マージ後CIは別途確認。
- #347 旧HEAD `e3a2fe4` 30/30成功。version parserが複数末尾改行を許容する問題を確認し、高々1個のLF/CRLFのみ許可する修正と正常・異常の回帰ケースを追加。#323/#348後developにnon-force同期、新HEAD `58a1f51151aca16878e6a503477843d15fb53e05`、behind 0。最新CI未完了、collector/CLI/WSL2未完了、Phase B未承認のためDraft維持。
- #346自身の旧HEAD `0ab7a16c` は30/30成功。今回の同期・追記後は再検証する。ローカルRust/Nix/OpenSpec未実行。保護設定・CIゲート・実機・release変更なし。

## 2026-11-28: UI操作回帰テスト統合と後続候補再検証

- #323 を develop へ通常squash merge（`088198cea0fbe1433ce9a8e242601d19e4967d5c`）。マージ前HEAD `a34307b` の全30/30、サーバー必須7/7（App 15368）、CodeQL、競合なし・未解決thread 0を確認。差分はUIテストと対応文書の2ファイル。既存同HEADの144 PNG独立検証記録とartifact metadataのSHA256一致を確認、今回ZIP再取得はしていない。develop反映を確認、マージ後CIは実行中。実機Tauri/OS操作は未検証。
- #348 の旧HEAD `0ae28db` は全30/30成功。archive 4 blobの一致・未完了task 0・canonical 18要件43シナリオの本文一致を再検証。#323統合後developへnon-force同期し `4b87dbfa95f4f585d2231f82173044d98e7140e5`、behind 0、5パスのみ。新HEAD CI完了まではDraft維持。
- #347（Managed Nix Phase A）旧HEAD `e3a2fe4` 30/30、#345（artifact download）旧HEAD `e60cd5d` 32/32、いずれも#323統合前の観測。実機collector/CLI/WSL2、破損digest注入等の残存条件は未完了。#344 は旧HEAD から競合・behind 3を観測し未統合。新しいdevelopとの再比較・CIが必要。
- RC.8 #271、Node P0 #275、実機受入、updater-disabledは引き続き独立ゲート。ローカルRust/Nix/OpenSpecなし、詳細branch protection API 403。管理設定・必須CI・リリース・実機変更なし。MCP memory専用サーバは未利用。

## 2026-11-27 朝: #332/#333統合、archive・診断修正

- #332 を通常squash merge（`f7c7349e4494d27e893f3b922a31efd4efde4f91`）、マージ前30/30・必須7/7成功。マージ後develop [CI 45875629484](https://github.com/Lamy210/nix_setting/actions/runs/45875629484) 31/31 success。前段の#341マージ後developも31/31 success。
- #333 を通常squash merge（`94fa162d44125b00b643c53c4c15e4437057e565`）、マージ前HEAD `8af6377` [CI 45875711065](https://github.com/Lamy210/nix_setting/actions/runs/45875711065) 30/30・必須7/7、clean/behind0、未解決thread0、レビュー要求なし。bootstrap-test実ログで追加6件成功。develop反映・protected=trueを確認。詳細レビュー保護APIは権限不足で未確認、独立承認を捏造せず、通常APIで統合。保護・CIゲート変更なし。マージ後CIは別確認。
- #323 旧HEAD `65a833e` は30/30成功。以前のmacOS15 atuin/instability build-script exit126は再同期後再現せず、原因は未確定。[UI job](https://github.com/Lamy210/nix_setting/actions/runs/45875744759/job/140102250019) でbehavior/failure recovery/update display/cancellationとartifact upload成功。実ZIPの独立検証は残存。新HEAD `a34307b` に#333後developをnon-force同期、最新CI待ち。
- #348 は#332のarchive専用Draft。18要件・43シナリオを本文同一でcanonical化、旧4ファイルをblob/mode同一で移動。旧HEAD `b4f86f8` 30/30成功。新HEAD `0ae28db` は#333後develop同期済み、strict validation/最新CI待ち。個別OSS採用なし。
- #347 はUnix record取得、bounded subprocess、path-only inventory、daemon preflight、JSON object限定、error終了判定を実装。旧HEAD `7f0c4e2` Core447/447（追加2件含む）成功、rustfmtの1差分でrust-quality/rust-check/ci-required failure、clippy未到達。[ログ](https://github.com/Lamy210/nix_setting/actions/runs/45861715847/job/140054299783) ではさらに前の445/445・fmt/clippy成功。新HEAD `e3a2fe4` はCIの整形指摘どおり修正し#333後developにnon-force同期、最新CI未完了。実行ファイル来歴・ACL/mount locality・daemon接続・collector/CLI/WSL2未接続、Phase B未承認。
- #324 `11f3207` 30/30、#345 `f008873` 32/32。最新developへの再同期と既存受入条件が残る。#299 Node P0、#278実機受入、RC.8 #271、updater-disabled、Mac A–J、実機変更・公開なし。#346自身も旧HEAD30/30を確認したが新HEADのCIを再検証する。

## 2026-11-27: GHCR回帰テスト統合と後続PRの同期

- #341 を通常squash merge（`636cce24a78d4dc6308e385bad65f7f43517e52c`）、developへの反映とGitHubのmerged=trueを確認。直前のHEAD `90be2a4` で30/30 success、指定Appの必須7/7 success、review COMMENTED 1件・未解決thread 0、clean、behind 0。保護設定・CIゲート変更なし。詳細レビュー保護設定は取得権限不足で未確認。マージ後developのCIは開始・未完了。
- #332/#333/#323 は旧HEAD 30/30 successだがGitHubがbehindを報告。変更パス重複なしでnon-force同期、各候補ファイルのblob/modeを保持。新HEAD #332 `495b4c0` ([CI](https://github.com/Lamy210/nix_setting/actions/runs/45848577190))、#333 `8a47837` ([CI](https://github.com/Lamy210/nix_setting/actions/runs/45848662349))、#323 `bce8516` ([CI](https://github.com/Lamy210/nix_setting/actions/runs/45848706431))。全required/full CI未完了、マージ未実施。
- #347 の書式修正HEAD `c56af0f` はrust-quality success（test/fmt/clippy）。全CI未完了。#324の同期HEAD `3561bbb` はrust-quality success、全CI未完了。どちらも#341統合後のdevelopからbehind。次回、差分再評価とCI確認を優先。
- RC.8公開・GHCR公開・実機変更なし。引き続きPR経由のみ、force/保護変更なし。

## 2026-11-26: rustfmt修正とLinux CI候補の同期

- #347 の旧HEAD `37d3599` の [rust-quality](https://github.com/Lamy210/nix_setting/actions/runs/45842703859/job/139988447711) は cargo test --locked 成功（Core 425/425、upgrade_inspect 14/14は内数）、cargo fmt -- --check の8差分でfailure、clippy未到達。CIの8 hunkを照合して整形のみ修正、現HEAD `c56af0f2604d1c6da8cf2a9f71a5ffef93a18753` の [再検証](https://github.com/Lamy210/nix_setting/actions/runs/45844331198) は未完了。実機collector・bounded subprocessは未実装のまま、CIを弱めない。
- #324 の旧HEAD `fd2a613` は30/30 success、実ログでNix desktop vendor-staging/vendor buildとcargo check --locked成功、Canonical署名・SHA256・systemd・13/13 E2Eを確認。GHCR経路は未実証。developから1 commit遅れを解消し、回帰Bats末尾19行と旧候補6ファイルのblob/modeを保持、現HEAD `3561bbb2ed89c41735bf45d1fd6172366fa8f75c`、behind 0、差分7ファイル。 [最新CI](https://github.com/Lamy210/nix_setting/actions/runs/45844537085) 未完了。#328/#329の変更後vendor実現は別途必要。
- 新規developマージなし、必須レビュー保護詳細API 403再確認。ローカルツールchain不在、GHCR公開・release・実機変更なし。

## 2026-11-26: Managed Nix Phase A の記録観測とCI再確認

- 承認済みPhase A設計 #259 / Issue #256 に従い、Draft [#347](https://github.com/Lamy210/nix_setting/pull/347) を作成・更新。旧HEAD `b2cca7e` は30/30 success。現HEAD `37d359968d105d772249b4df90e77350b0986c92` では注入Readerからのreceipt（1 MiB）/ownership（64 KiB）制限付き読取・型付きinstaller版、metadata結果集約、旧形式・破損・I/O・版不一致・上限・情報非出力など合計14 unit testを追加。open/read NotFoundを不在扱いせず、明示MissingとUnavailableに分離。既存install/repairや実ホストには未接続。最新 [CI 45842703859](https://github.com/Lamy210/nix_setting/actions/runs/45842703859) 未完了。ローカルRust/Nix/openspecは利用不可。次は安全なファイル取得、bounded subprocess、local daemon制約、CLI/WSL2。Phase Bは別承認。
- [#278](https://github.com/Lamy210/nix_setting/pull/278) は33 commit遅れをnon-force解消し、現HEAD `44262a27b560dc244a7cf5a19bbb6ff88403993f` で全32/32 success。 [Apple Silicon専用CI 45818456730](https://github.com/Lamy210/nix_setting/actions/runs/45818456730) 実ログでinstaller/receipt 2.35.4、観測client 2.35.4、ローカルflake、uninstall/reinstall/final cleanupを確認。実Mac A–J・既存ホストdaemon・採用判断は未完了。
- #299 同期HEAD `2fdde6d` は30/30 success、#345 `f008873` は32/32 success、#324 `fd2a613` は30/30 success。各PRの残存受入は維持。#346の旧HEAD `bff215d` は30/30 success、今回の記録変更後のCIは別途確認。
- develop `3f13aa4` への新規マージなし。ブランチ保護の必須レビュー詳細はAPI 403、迂回しない。RC.8公開、updater、実ホスト変更なし。

## 2026-11-26: artifact実取得検証とNodeセキュリティ候補の同期

- [#345](https://github.com/Lamy210/nix_setting/pull/345) を更新し、非releaseのartifact互換性canaryを追加。HEAD `f008873026870ecd0cc0fb448c724af2e573a349` の [canary run 45807074800](https://github.com/Lamy210/nix_setting/actions/runs/45807074800) は2/2成功。既存upload SHAで2個のダミーartifactを生成し、v8 downloadで両SHA256・ディレクトリ構造・内容一致、存在しないartifact名のエラーを実ログで確認。ローカルfixture9ケース・YAML構造・bash構文も成功。破損サービスdigestの注入・実配布物は未検証。通常CI/CodeQL全体の成功は別途必要。
- [#299](https://github.com/Lamy210/nix_setting/pull/299) のdevelopから16 commit遅れ・競合を解消。現HEAD `2fdde6d3629a6682c969fc7eca300321f33c7f0a` はdevelop `3f13aa4` を親に持つnon-force merge、behind 0。競合2ファイルではGit/ARM64の既存検査を保持してNode候補の検査を追加し、残り11ファイルのblob/modeを維持。 [新HEAD CI](https://github.com/Lamy210/nix_setting/actions/runs/45807360319) は未完了。実機Node/mise、C++ ABI、配布物・RC受入は別ゲート、Draft維持。
- developへの新規マージなし。必須レビュー保護APIは再確認して403。#332/#333/#323/#341のGreenを再確認したが、保護設定を迂回しない。RC.8公開・実機変更・ブランチ保護変更なし。

## 2026-11-26: PR統合前確認とAction更新の修正

以下の旧スナップショットより本節の記録を優先する。CIとHEADは観測時点の記録であり、後続更新後の成功を保証しない。

- #331 は develop に squash merge 済み（`3f13aa45d7c9d551e4020ab14178d6538bad24de`）。本セッションで新たな develop マージは行っていない。
- #332・#333・#323・#341 はそれぞれ最新HEADのチェック30/30成功、developからbehind 0、未解決レビューthread 0。#341は回帰テスト差分を再レビューしDraft解除。必須ステータス7件の設定は取得できたが、必須レビュー数・CODEOWNERS等の完全な保護設定はAPI 403で未確認。マージ承認とみなさず保護を迂回しない。
- #339 は固定SHA許可リスト不一致でlint/bootstrap-test failure。後継Draft [#345](https://github.com/Lamy210/nix_setting/pull/345) HEAD `67f5cee47c6364bd3ccc83cd73e71b14fa81cf1f` で download-artifact v8.0.2、許可リスト、回帰テストを同時更新。上流固定SHAのNode24・digest-mismatch入力を確認し、ローカルでscript blob一致・bash -n・新SHA許可/旧SHA拒否/可変タグ拒否を実行。Bats全体・Nix・実artifact互換性・最新CIは未確認。#339は後継採用まで未マージ。
- #337 は複数Rust/Windows系ゲート失敗、#344 はCodeQL neutral（通常26成功）。独立lock/vendor整合性、コードレビュー、最新CIを別途確認。Draft設計PR #340/#342/#343 は提案承認前に実装しない。
- RC.8の公開、実機セキュリティ受入、updater設定、ブランチ保護、CI設定は変更していない。次は管理者によるレビュー保護の確認、#345のCIと非公開artifact実動作検証、既存Green PRの逐次統合・マージ後CI。

## 2026-11-17: Gitセキュリティ更新統合・開発コマンド修正の再検証

以下の過去スナップショットは当時の記録であり、現在のCI・マージ状態について本節を優先する。

- #330は develop に統合済み（`10a22fdf`）。Nix OSS採用ポリシーの運用実装 #332 と archive は別段階。
- #334 は Git 2.56.1 の管理経路に限定したセキュリティ更新を develop に squash merge（`565cc2d204378e16322827264a2a979e6324bd3c`）。マージ前 [通常CI 26/26](https://github.com/Lamy210/nix_setting/actions/runs/43973074497)・CodeQL 3/3成功。実機Keychain・認証付きHTTPS/SSH・署名検証・cross/static・全外部Gitの更新は未確認。マージ後のdevelop CIは別途確認する。
- #331 の旧HEAD `c64da8b` は [通常CI 25/25](https://github.com/Lamy210/nix_setting/actions/runs/43972649473)・CodeQL 3/3成功。#334との重複は STATUS のみと確認し、両方の履歴を保持して同期する。同期後のCIは未確認。固定nhのバイナリ実行・実機適用は未実施。
- #332・#333 の旧HEADの通常CI 25/25・CodeQL 3/3成功。最新develop との統合・再検証・マージは別途必要。RC.8のリリース受入条件は変更しない。

## 2026-11-17: Git 2.56.1 セキュリティ更新候補（マージ前の記録）

- 固定済み nixpkgs の Git 2.55.0 を、公式配布元の SHA-256 で固定した 2.56.1 に更新する候補を作成。root flake.lock は変更せず、Home Manager の共通 CLI と root maintenance shell で同じ derivation を使用する。
- 初回 CI [43968752712](https://github.com/Lamy210/nix_setting/actions/runs/43968752712) は Git installCheck の t1017 で13件失敗。nixpkgs [945c71b](https://github.com/NixOS/nixpkgs/commit/945c71b6e5d32f15db9c075c2798bc9d9247a31f) の POSIX sh 修正、および [885841e](https://github.com/NixOS/nixpkgs/commit/885841efdf491abdad7893f474676a85dc6a7a35) の旧 cross Rust 置換削除を移植。installCheck は無効化しない。
- `checks.git-version` で version / init / commit / clone / HTTPS helper / macOS credential helper を検証し、Linux ARM64 native runner、Home Manager 生成物、maintenance shell と Linux real apply の実際の実行ファイル同一性を確認する CI を追加。修正後 CI・実機適用・cross/static build・認証付き通信は未確認。OS 同梱 Git、外部 Git、独立テンプレート、他パッケージ内部の Git（初回 CI で git-minimal 2.55.0 を観測）は一律更新されない。
- 修正後 CI 43972611542 の actionlint は devShell の意図的な内側 Bash 展開を SC2016 として報告。専用シェルスクリプトに分離し、検証内容・lint の厳格性を保持。新 HEAD の CI は未確認。
- nixpkgs が 2.56.1 以上に追いついた場合は標準パッケージを採用する。マージ条件は現 HEAD の必須 CI 成功と互換性レビュー。RC.8、既存のリリース保護・他のセキュリティ課題には変更なし。

## 2026-11-15: 開発コマンドのFlake参照修正（提案中）

- 現行FlakeのmacOS属性は `darwin-aarch64`。旧 `macbook-air` 参照をルートjustfile・README・ARCHITECTURE・switch-guideから除去し、nhの明示ターゲット指定を使用する修正を別PRでレビューする。実機の適用は未実施。通常適用はSchneeForge CLIを使用する。
- 既存 `ci-scripts.bats` に静的回帰検査を追加。CI完了・実機実行を成功とはまだ記録しない。
- #330はポリシー提案のDraft。HEAD `615cc5a4` のcheck 25/25・CodeQL 3/3が成功したが、個別strict validation・提案承認・管理側required設定の確認は別途必要。ポリシー実装やcanonical spec同期は未実施。

## 2026-11-08: PR #305 マージ、Node セキュリティと日本語 PR 運用

- **#305 を develop へ squash merge:** `d81697a6750fc4b6ec4a853052d34fe551ed0a46`。変更対象はこの STATUS のみ。マージ前の current-head CI は 22/22 成功。旧スナップショットに含まれる「#305 未マージ」相当の記載より本項が優先する。
- **#299 は引き続き Draft:** HEAD `b5272041481a9f228a59eb1e1a6a21ca5adab628` の [CI 42360455840](https://github.com/Lamy210/nix_setting/actions/runs/42360455840) は 22/22 成功。ただし実機 Node/mise/プロセス棚卸し、C++ addon の互換性、リリース配布物の検証は別ゲート。`v0.2.0-rc.8` は未公開のまま。
- **依存更新 PR:** #295/#296 はCI成功でもリリース・自動更新ワークフローの実経路レビューが必要。#290〜#293 はRustのメジャーバージョン更新、複数workspaceのlockfile整合性・macOS/Windows動作のレビューが必要。
- **PR 文書運用:** 人が作る PR のタイトル、本文、レビューコメントは日本語を基本とし、外部ボット PR はレビュー時に日本語の判断を記録する。既存のブランチ保護・OpenSpec・CI ゲートは変更しない。



## 2026-11-07 evening JST: #304 merged; Node/pnpm transitive security regression under review

**This checkpoint supersedes dated snapshots below; earlier CI states are historical, not current.**

- **Protected develop:** [#304](https://github.com/Lamy210/nix_setting/pull/304) was **squash merged** as `9afe23baf2634756029a5e049d6d26825ed6a416` after **26/26 final-head CI checks succeeded** including all seven branch-protection contexts, macOS 15/26, release-artifact, Windows and Linux. It adds a strictly read-only host Node audit with fail-closed UNKNOWN/FAIL classification and 11 Bats regression cases. No user's machine has been inspected or updated by this merge. The post-merge develop workflow is separately running; do not treat pre-merge success as post-merge success.
- **Confirmed Node/pnpm security gap:** Draft [#299](https://github.com/Lamy210/nix_setting/pull/299) CI [42359540999](https://github.com/Lamy210/nix_setting/actions/runs/42359540999) showed a patched `node` **24.22.2** in the independent Node template, while `pnpm 11.20.0` launched its own **Node 24.18.1**. This was an executable finding, not merely a packaging hypothesis. The separate pnpm process can be missed by a PATH-level version check.
- **Candidate correction:** root Nixpkgs default pnpm 12 is a native Rust binary; standalone template pnpm 11 is a Node script. The template now overrides the actual `nodejs-slim` interpreter to the pinned Node 24.22.2 while root retains the reviewed native pnpm. The Linux standalone template's full offline Node+pnpm+Bun smoke **passed** after the correction ([CI job](https://github.com/Lamy210/nix_setting/actions/runs/42359963779/job/128366172410)). The same test validates pnpm's own interpreter, project scripts and Bun 1.4.4, without downloading dependencies. Do not assume root or macOS passes until independently observed.
- **#299 remains Draft / unmerged:** non-force synchronized with develop, current head `b5272041481a9f228a59eb1e1a6a21ca5adab628`; latest-head CI, macOS, native C++ addon ABI and mixed-closure review, real host/mise/process inventory, and separate release acceptance remain. The active OpenSpec Node security change has an explicit package-manager interpreter requirement; no false claim that native Rust pnpm itself runs Node.
- **Release gate unchanged:** `v0.2.0-rc.8` remains untagged and unpublished; Node P0 [#275](https://github.com/Lamy210/nix_setting/issues/275) and release [#271](https://github.com/Lamy210/nix_setting/issues/271) remain open. Actual host acceptance A–J, signed supply-chain attestations/asset checks and updater-disabled confirmation are independent from Nix shell CI. Apple Developer ID signing/notarization is intentionally not used; this is not a stable release.

## 2026-11-06 22:46+ JST: #294 merged, #299 platform security evidence, RC.8 still blocked

**This is the latest dated checkpoint. Older entries below are historical snapshots and their 'open', 'pending' and 'current' labels must not override this section.**

- **Protected `develop` at checkpoint:** `ea3b1579e19618702f6c30d1bbe66057030ccc83`. #300 corrected malformed Dashboard channel OpenSpec scenarios and was merged to develop at `1047d84b3c33638cc6b9087401c93ab49ea5bf2d` after [22/22 CI jobs successful](https://github.com/Lamy210/nix_setting/actions/runs/42132290765).
- **#294 merged:** Dependabot `cachix/install-nix-action` v31.11.1→v31.11.3, pinned immutable SHA across five workflows, was [22/22 successful at latest HEAD](https://github.com/Lamy210/nix_setting/actions/runs/42143100089) and squash merged at `ea3b1579e19618702f6c30d1bbe66057030ccc83`; zero unresolved review threads, no force push/required-check bypass.
- **Draft #299 has NOT merged, P0 #275 stays open:** current security candidate HEAD `e5e691cfe2c7b8fcb5776d45c72767a4c98543c1`, based on #294's merged develop history with no force push. **Previous** macOS 15 (ARM64, Xcode 26.3) and macOS 26 (ARM64, Xcode 26.6) checks both passed their actual Node candidate steps for root, independently locked Node template, and independently locked devenv template ([CI 42142118855](https://github.com/Lamy210/nix_setting/actions/runs/42142118855), whose historical OpenSpec/aggregator failures preceded #300). Linux root/Node/devenv passed analogous probes. Each process returned Node **24.22.2**, Brotli **1.2.1**, c-ares **1.34.9**, and a Nix store executable with expected library closure entries. This does **not** prove all host binaries have been updated.
- **Exact source recipe provenance verified:** independently inspected NixOS/nixpkgs pin `a048ecb498d4f232d2963b19496bec9b196b990c`. [Node 24 derivation](https://github.com/NixOS/nixpkgs/blob/a048ecb498d4f232d2963b19496bec9b196b990c/pkgs/development/web/nodejs/v24.nix) declares 24.22.2 / source SHA256 `8fe2ec1723bb9f8d0b683907c82708debbeda64af21cb2aa214c4241eed0a061`; [shared inputs](https://github.com/NixOS/nixpkgs/blob/a048ecb498d4f232d2963b19496bec9b196b990c/pkgs/development/web/nodejs/nodejs.nix) use external Brotli and c-ares; [Brotli 1.2.1](https://github.com/NixOS/nixpkgs/blob/a048ecb498d4f232d2963b19496bec9b196b990c/pkgs/by-name/br/brotli/package.nix) and [c-ares 1.34.9](https://github.com/NixOS/nixpkgs/blob/a048ecb498d4f232d2963b19496bec9b196b990c/pkgs/by-name/c-/c-ares/package.nix) declare pinned source hashes. Source recipe review is separate from independently verified ELF/Mach-O binary linkage and host acceptance.
- **New strict Node CI:** [run 42228852455](https://github.com/Lamy210/nix_setting/actions/runs/42228852455) was running at this checkpoint after the final probe change. It rejects unpatched runtime Brotli/c-ares and non-Nix binaries, collects `otool -L` (macOS) or `ldd` (Linux), and fingerprints the executable with SHA-256. Require a **fully successful latest HEAD** before #299 could be accepted; it remains Draft pending complete source/binary review, mixed-closure ABI assessment and external host acceptance.
- **Distribution and host security are separate gates:** CI `release-artifact-check` can verify macOS CLI/DMG portability/smoke and Linux musl assembly, but actual **tag-built** checksums, SBOM, cosign/SLSA/GitHub attestations, Gatekeeper/Finder and downloaded assets cannot be verified before RC.8 is built. The user's real Mac `node` / `mise`, running processes, install/rollback / disposable Apple Silicon Final Acceptance A–J and updater repository variable are **unknown, not passed**. Do not activate updater or change host settings.
- **STATUS #281 disposition:** documentation may merge separately as an accurate release-readiness snapshot while #299 remains **explicitly deferred**; a completed green current-head CI is mandatory before #281 itself merges. Historical STATUS sections are preserved for audit trail.
- **RC.8 remains untagged/unpublished** pending Node P0, Managed Nix safety, supply-chain and release pretag gates, explicit publish approval and upstream release metadata correction (GitHub `/releases/latest` still treats rc.1 as non-prerelease; latest public preview is rc.7). Apple Developer ID signing / notarization will not be used; GUI updater must remain disabled. Do not infer these conditions are met from package-version checks.

## 2026-11-06 10:08+ JST: protected-branch integration and release gate checkpoint

- **Merged #287** Node security OpenSpec design-only to develop `63806e2a`; **merged #289** desktop serde_json patch-only `f807c439`; **merged #298** test-only ETXTBSY bounded retry `9147299d49ae30afae6adfebae98710d59de7cd6` after [22/22 current-head checks](https://github.com/Lamy210/nix_setting/actions/runs/42034731767). No production git retry behavior was changed.
- **Observed protected develop head when this snapshot was recorded:** `9147299d49ae30afae6adfebae98710d59de7cd6`. The [develop check run 42131602852](https://github.com/Lamy210/nix_setting/actions/runs/42131602852) failed because an existing OpenSpec `core-operations` dashboard channel scenario lacked a `THEN`; no required gate was bypassed.
- **PR #300** is a separate one-file specification-only fix, splitting source channel present/absent into two `WHEN/THEN` cases. As of snapshot [run 42132290765](https://github.com/Lamy210/nix_setting/actions/runs/42132290765) had 20/21 green, with macOS 26 Home Manager work still in progress. Merge only after every protected check passes.
- **PR #294** pinned Cachix install-nix-action 31.11.3 across five workflows; its non-force updated head `c8f278e821a62f89b1ee79d3c5a63dc09a2b425f` passes 20/22 but still fails the identical upstream-in-develop OpenSpec scenario. After #300 merge, resync non-force, rerun and require all checks before merge.
- **Draft PR #299** tests a separately locked Node 24.22.2 package (Brotli 1.2.1, c-ares 1.34.9) in root, independent Node template and independent devenv template; all three **Linux actual runtime probes passed** at [CI 42133132799](https://github.com/Lamy210/nix_setting/actions/runs/42133132799), with only OpenSpec + dependent aggregator red (20/22). These are version+Nix store closure-name checks, not independent source ABI proof or host remediation. A follow-up on #299 also adds macOS 15/26 actual runtime probes for all three shells; latest-head checks still required. Keep Draft until reviewed.
- **This STATUS PR #281** must remain after #300, #294 and a separately accepted #299 or explicit deferral; status changes must accurately reflect all latest protected commits. This section is a dated snapshot, not an assertion that CI will pass or all earlier historical runs were green.
- **RC.8 remains untagged and unpublished**. Pre-tag gates: Node #275 secure dependency provenance + all supported shell/host paths, Managed Nix safety and release supply-chain evidence, repo variable `SCHNEEFORGE_UPDATER_ACTIVATED` unset/false, release/* protected PR and current-head CI. Apple ID/Developer ID signing/notarization are not used; GUI updater remains disabled. Disposable Mac A–J remain post-tag *provisional RC* acceptance before stable endorsement. Latest public prerelease remains v0.2.0-rc.7, and releases/latest misclassification of rc.1 remains an independent task.

## 2026-11-05 evening JST: review and protected-branch integration handoff

- **Merged Node security design-only PR #287** into protected `develop` as `63806e2a849452a3c2794ed7c19306d68a654674`, after 22/22 successful latest-head checks. This does **not** upgrade actual Node binaries or close #275. The three independent Nix entrypoints and patched Brotli/c-ares provenance remain release blockers.
- **PR #289** (desktop `serde_json` patch in `apps/desktop/src-tauri/Cargo.lock` only) synced without force to `develop@63806e2` at `70e39378306501d6e1426091357a2e47ee14d0cc`. GitHub branch protection rejected the old-head merge as 7 required checks were newly expected; current-head CI [run 42021976828](https://github.com/Lamy210/nix_setting/actions/runs/42021976828) must pass before merge.
- **PR #294** (immutable `cachix/install-nix-action` SHA update across five workflow files) synced without force to `develop@63806e2` at `19da331485f0aa64194cfc1a03335034836cdbe8`; current-head CI [run 42022067223](https://github.com/Lamy210/nix_setting/actions/runs/42022067223) must pass before merge.
- **This STATUS PR #281** is documentation-only. Integrate it **after** #289/#294 or re-align its dated snapshot, and require its own current-head protected checks. No check bypass or force-push.
- **RC.8 is blocked**: no tag, no release asset, no deployment or host security fix is asserted. See [#271](https://github.com/Lamy210/nix_setting/issues/271) / [#275](https://github.com/Lamy210/nix_setting/issues/275). Apple Developer ID signing and notarization remain out of scope; production GUI updater activation must be verified disabled before any future prerelease tag.


## 2026-11-05: verified integration, repaired CI regression and security release gate

- **Current protected develop:** `820776074647a104a454a664892950233a5c036f`. [#288](https://github.com/Lamy210/nix_setting/pull/288) merged at `80acb9fc698e62dadc95acba1213f99021402f88`; unsigned RC policy [#286](https://github.com/Lamy210/nix_setting/pull/286) merged at `b9934074e8e5d5f882e35331e7a69ee3c69fd6b7` with **22/22 latest-head CI successes**; focused Rust bootstrap test fixture [#297](https://github.com/Lamy210/nix_setting/pull/297) was **squash merged** at `820776074647a104a454a664892950233a5c036f` after **22/22 latest-head CI** ([run 41918050153](https://github.com/Lamy210/nix_setting/actions/runs/41918050153)). #297 touches only the fake-git fixture, stages writer-closed executable then renames atomically; no production clone behavior changed.
- **Post-merge CI regression and fix:** [develop run 41916666197](https://github.com/Lamy210/nix_setting/actions/runs/41916666197) after #286, and earlier [STATUS #281 run 41917342140](https://github.com/Lamy210/nix_setting/actions/runs/41917342140), **failed** `rust-quality` on `bootstrap::tests::clone_repo_preserves_non_utf8_destination_bytes` with `fake-git: Text file busy (os error 26)` (410 pass, 1 fail); dependent `rust-check` failed closed. The same test passed with 411/411 in #297 and fmt/clippy succeeded. The previous failed runs are not retroactively green; check new protected develop and STATUS head separately before closure.
- **Node 24 security P0 is still open:** [#287](https://github.com/Lamy210/nix_setting/pull/287) OpenSpec **design only**, Ready for review, non-force synced to current `develop` as `cf3eb587e98cdbc2914ad5c5e3c9b47e71800710`, fresh CI pending (prior synced head passed 22/22). Root Nixpkgs lock `fe13242281a67641c0102cdb1087f0ebe586c7df` declares Node **24.21.0**, Brotli **1.2.0**, c-ares **1.34.8**; Node template independent lock `2fcb964de67fcf60b43471c55d5d99e61a9ccb5a` declares Node **24.18.1**, Brotli **1.2.0**, c-ares **1.34.8**. These are source recipe values, **not** evidence of active patched binaries or dependency closure. Devenv template lacks a committed lock and its `nix develop` runtime execution is skipped in current CI. Root + node + devenv must execute verified Node >=24.22.2 and patched shared/bundled Brotli/c-ares before [#275](https://github.com/Lamy210/nix_setting/issues/275) closure.
- **Other integrations pending:** desktop serde_json patch-only [#289](https://github.com/Lamy210/nix_setting/pull/289) non-force synced as `e9d3ab8501d97f280350075bfaf67b02a867f845`; pinned Nix Action 31.11.3 [#294](https://github.com/Lamy210/nix_setting/pull/294) non-force synced as `33e372a12ae760b41bd7d72bd77a6d3494f8a893`. Original synced heads had clean Rust quality and largely passing CI but latest **new heads require all protected checks before merge**. These remain separate from riskier #290/#291/#292/#293 and release/action major changes #295/#296; Draft #257/#278 deferred.
- **Release/host acceptance:** `v0.2.0-rc.7` is latest published prerelease; `v0.2.0-rc.8` is **not tagged**. Required Node P0, Managed Nix ownership/safety, current-head CI, attestation and explicit publish decision remain. The new unsigned/unnotarized release policy only permits a provisional/test-only prerelease after pretag gates; actual Apple Silicon Finder, install.sh/TTY and Managed Nix A–J must then pass before stable/accepted status. First-run bootstrap independent trust [#268](https://github.com/Lamy210/nix_setting/issues/268) remains open. Track [#271](https://github.com/Lamy210/nix_setting/issues/271).

## 2026-11-04: security integration / unsigned Preview / review handoff

- **Merged to `develop`:** owner-only machine input creation [#285](https://github.com/Lamy210/nix_setting/pull/285) → `02c53ecb2cac439f72a3242d22b9691bfc2991ad`; Rust Actions immutable SHA pinning [#283](https://github.com/Lamy210/nix_setting/pull/283) → `03ab82e6a96d70abe7476cfdec08a0af63325625`; review-only Dependabot policy [#282](https://github.com/Lamy210/nix_setting/pull/282) → `eb9aa548e39dbca52bcc49491241fa9dbcdcbed9`. Last #282 HEAD was 22/22 checks success; merge protected branch via squash, no force push.
- **Dependency update operational result:** Dependabot opened #288–#296 for both Cargo workspaces and GitHub Actions. This proves PR generation is enabled, not that all dependency updates are safe. Major jumps (e.g. `dirs` / `sha2` / update-flake-lock Action) require compatibility/security review; **do not automatically merge** or assume grouped patches are security remediations.
- **Apple-ID-free Preview:** [#286](https://github.com/Lamy210/nix_setting/pull/286) updated to HEAD `201228b0982551c39c7f3f49a42661f80be1f3a2` (latest CI pending). Release process distinguishes **tag-before public-test-only RC** (Node/Managed Nix P0 + required CI/artifact gates must already be green) from **post-tag Final Acceptance A–J**, run against that exact release's CLI / DMG / checksums. A–J incomplete → never call the RC accepted/stable; failures require a new RC. Apple Developer ID signing/notarization deliberately absent, Gatekeeper not automatically bypassed; `SCHNEEFORGE_UPDATER_ACTIVATED` must be verified false before candidate tag. Check docs `RELEASE.md` + `docs/testing/macOS-final-acceptance-checklist.md` in #286.
- **Node security spec:** [Draft #287](https://github.com/Lamy210/nix_setting/pull/287) updated HEAD `504b534a3e21efd44a0ac117e0cfac5a2acf82fd` (latest strict OpenSpec / CI pending): pins for root + standalone Node + currently-unlocked devenv; execute actual Node in each, assert Node 24 >=24.22.2 with reviewed dynamic/static Brotli/c-ares provenance. **No runtime fix merged**, P0 [#275](https://github.com/Lamy210/nix_setting/issues/275) remains open.
- **Other Drafts:** `flake.lock` [#257](https://github.com/Lamy210/nix_setting/pull/257) and provider `nix-installer 2.35.4` [#278](https://github.com/Lamy210/nix_setting/pull/278) are **deferred**; partial hosted macOS CLI lifecycle passing does not substitute Finder / `install.sh` / nix-darwin full A–J.
- **Security/supply chain:** GitHub Actions signatures/attestation are **cosign keyless + SLSA provenance / hashes**, *not* Apple Developer ID signatures or Apple notarization. Already published release remains `v0.2.0-rc.7`; `v0.2.0-rc.8` has **no tag**. First-run bootstrap trust issue [#268](https://github.com/Lamy210/nix_setting/issues/268) and release readiness [#271](https://github.com/Lamy210/nix_setting/issues/271) are open. Before any new RC tag, check Node P0, provider safety, supply-chain CI and production updater disabled. Only after that provisional release can A–J on exact release assets be attempted.

## 2026-11-03: Release readiness / Managed Nix 統合状況

- **開発統合:** PR [#273](https://github.com/Lamy210/nix_setting/pull/273) の Rust fake-git ETXTBSY 限定リトライを squash merge（`01ca1e5`）。PR [#272](https://github.com/Lamy210/nix_setting/pull/272) の RC 版案内・リリース条件を squash merge（`fb36865`）。PR [#259](https://github.com/Lamy210/nix_setting/pull/259) の read-only Nix 更新診断 **OpenSpec 設計のみ**を 26/26 CI で承認・squash merge（`162826b`）。
- **OpenSpec 実装待ち:** `add-managed-nix-upgrade-safety` Phase A `schneeforge nix upgrade inspect [--json]` は未実装。所有者、クライアント、daemon の確認は別々に行い、更新処理は Phase B の別承認。既存ホストのNix修復は未完了（[#256](https://github.com/Lamy210/nix_setting/issues/256)）。
- **Draft #278（新規インストール用 provider）:** `nix-installer 2.35.4` の pin と3アーキテクチャの SHA256 のみ変更。最新 HEAD `fdc10a6` で専用 Apple Silicon install→二重インストール拒否→uninstall→reinstall→final cleanup が [CI success](https://github.com/Lamy210/nix_setting/actions/runs/41579260712)。一般CI **27/27 checks 成功**。手動 macOS Final Acceptance A–J（Finder、install.sh/TTY、nix-darwin rollback）を待って **未マージ**。旧2.35.3 Draft [#244](https://github.com/Lamy210/nix_setting/pull/244) は後継への移行に伴いクローズ（未マージ）。
- **Draft #257（依存 lock）:** `home-manager`、`nix-darwin`、`nixpkgs` だけの `flake.lock` 更新。最新 HEAD `81acda6` で **26/26 checks 成功**。実機 activation と依存互換性の評価前に自動マージしない。
- **Node セキュリティ P0:** `nodejs_24` は現行の根元と node/devenv template の3経路で別々に解決。確認済み nixpkgs revision `1c89083e` は Node **24.21.0** のままで、24.22.1 security floor 未達。Node 24.22.2 / Brotli / c-ares の実行時 closure とホストを検証する（[#275](https://github.com/Lamy210/nix_setting/issues/275)、[#265](https://github.com/Lamy210/nix_setting/issues/265)）。
- **CI:** macOS preview Xcode 27.1 は一度 `/nix/var/nix/db/big-lock: Permission denied` で失敗し、その後の `develop` run は成功。原因未確定、失敗時の読み取り専用診断PR [#280](https://github.com/Lamy210/nix_setting/pull/280) は **26/26 checks 成功後に `c79af90` で develop へ squash merge 済み**（[#279](https://github.com/Lamy210/nix_setting/issues/279)）。週次 Lix mutable lock（[#276](https://github.com/Lamy210/nix_setting/issues/276)）、SBOM typepy mismatch（[#277](https://github.com/Lamy210/nix_setting/issues/277)）、Actions の自動 PR 作成権限（[#240](https://github.com/Lamy210/nix_setting/issues/240)）は未解決。
- **Release:** 公開プレビューは `v0.2.0-rc.7`。次の `v0.2.0-rc.8` は未タグ付け。Node P0・公開前CI/配布物ゲート合格までは RC を発行しない。公開したRCも実機 A–J と cosign/SLSA attestation の検証が完了するまでは正式版・受入済みとしない（Apple Developer ID 署名・公証とは別）（[#271](https://github.com/Lamy210/nix_setting/issues/271)）。`releases/latest` は過去の rc.1 が誤って非prerelease扱いのため rc.1 を返す状態が継続（Release metadata修正要）。

- **セキュリティ対応:** [#282](https://github.com/Lamy210/nix_setting/pull/282) はCargo×2・GitHub ActionsのDependabot週次更新ポリシー、[#283](https://github.com/Lamy210/nix_setting/pull/283) はRust GitHub Actionsの可変tag 15か所をSHA固定する提案。両PRは旧headで全CI成功し、#284マージ後の `develop` に同期して新head CI 検証中。CodeQL `rust/cleartext-logging` 対応 [#284](https://github.com/Lamy210/nix_setting/pull/284) は `schneeforge doctor` のユーザー名・HOME・hostnameを秘匿し、26/26 CI 成功後 `f8d6056` で squash merge 済み。machine input (`machine.nix`) を0600で作成する [#285](https://github.com/Lamy210/nix_setting/pull/285) は初回CIのテストimport・rustfmt不備を修正し、新head CI実行中。実際のSecurityタブopen alert一覧はGitHub連携から取得不可で、警告解消は未確認（[#265](https://github.com/Lamy210/nix_setting/issues/265)）。

## 2026-10-27: Managed Nix receipt marker の安全な状態分類（PR #258 マージ済み）

- `StatusProbe` は以前、receipt が存在しても JSON parse に失敗すると installation marker と見なさず `Missing` / `Broken` へ誤分類する場合があった。`schneeforge nix repair` が stale ownership record を誤削除するリスクのある条件を修正した。
- PR [#258](https://github.com/Lamy210/nix_setting/pull/258) は最終 HEAD `cd371b2` で **26/26 checks 成功**（`rust-quality`, `managed-nix-e2e`, macOS 15/26, `release-artifact-check` 等）を確認後、`develop` へ **squash merge**（`74b1905a66e0f8b21c27766c53a01b18f19e1458`）。破損 receipt + ownership、破損 receipt 単独、dangling symlink の回帰テスト3件を追加。
- 公開 `StatusProbe` に `receipt_exists` を追加したため、外部クレートが struct literal を直接作成する場合にはソース互換性への影響がある。リポジトリ内の呼び出しは更新済み。外部利用状況は unknown。
- PR [#259](https://github.com/Lamy210/nix_setting/pull/259) は `add-managed-nix-upgrade-safety` の **OpenSpec設計 Draft**。read-only 診断の提案承認前に新機能を実装しない。PR #259 のCIと実機の管理主体確認は別の gate。
- Issue [#256](https://github.com/Lamy210/nix_setting/issues/256) は未完了。PR #258 は既存Nix daemonの更新や脆弱性修正の実機適用を意味しない。
- PR [#261](https://github.com/Lamy210/nix_setting/pull/261) は 26/26 checks 成功後、`develop` へ squash merge（`eefb87629e5637330a52008808875e44c8d9aeb9`）。`/nix/store` と `/nix/var/nix` の dangling symlink を installation marker とみなし、`existing_nix_detected()` の再インストール拒否にも同じ fail-closed policy を適用。回帰テスト3件を追加。
- Draft #244 / #257 は引き続き release / compatibility acceptance 待ち。未承認の Draft を自動マージしない。

## 2026-10-23: CI / dependency update follow-up

- PR #251 (`fix(ci): respect closed installer bump PR decisions on reruns`) は最終 HEAD `ada7f18` の 26/26 checks が成功した後、`develop` へ squash merge 済み（`e869546`）。fork 同名 PR の誤認、CLOSED/MERGED PR の再作成、事前確認前の branch push を防止。
- Draft PR #248（2026-10-18 の `flake.lock` 回復）は HEAD `ec37bcf`、当時の `develop` との差分は `flake.lock` のみ。その後 PR #253 が `develop` にマージされたため、再同期と最新版の CI / upstream 互換性 / リリース受入確認が必要。Draft を維持してマージしない。
- `develop` push run [39811684901](https://github.com/Lamy210/nix_setting/actions/runs/39811684901) で `managed-nix-e2e` の Docker systemd 初期化に失敗（`setup_file`, `docker exec systemctl` exit 127）。musl release build は成功、12件の lifecycle tests は実行前に中止。真因は未確定であり flaky と判定しない。
- PR #253（Docker E2E 起動時の fail-fast・apt/systemd ログ診断・モック Docker Bats）は最終 HEAD `cf500975` で 26/26 checks 成功後、`develop` に squash merge 済み（`a46c77c`）。**既存 lifecycle gate の条件は緩和していない。** 以前の `develop` run `39811684901` の apt/systemd 真因は未確定。
- Issue #252 の macOS CI 計測基盤は PR #254（オフライン時間計測レポーター・7件の回帰テスト・入力データ収集手順）を最終 HEAD `c54a3e2` の 26/26 checks 成功後、`develop` へ squash merge 済み（`f9c5b53`）。追加レビューでは、複数時点で取得した同一 job ID の queued→completed スナップショットを先着優先で集計し、成功結果を落とすリスクを発見。後続 PR で completed 優先・矛盾する完了データの fail-closed・追加回帰テストを実施中。計測は高速化ではなく、成功実行10件以上・cache provenance が次の前提。
- Issue #240（定期依存更新 PR 作成の repository/org 権限）は未解決。Draft #244（nix-installer 2.35.3）は macOS lifecycle/配布受入完了までマージ禁止。


## 2026-10-21: repository path identity（実装完了・OpenSpec同期）

- 設計 PR #237、OpenSpec strict 検証修正 PR #241 (`03e750c`)、実装 PR #238 (`2ffcf1e`) を `develop` に squash merge 済み。
- Rust Core の `RepositoryPath` / typed `EffectiveSourceRef`、`OsString` 対応プロセス引数、CLI `--repo: PathBuf`、Desktop/Tauri の OS-native repository 解決に移行した。Linux の non-UTF-8 repository path と fake process argv を regression test で検証。
- PR #238 の最終 HEAD `505b968` は Actions run `39519506446` で required CI、Rust、OpenSpec、macOS 15/26、Windows、CodeQL、release-artifact を含め全ジョブ成功。OpenSpec strict 問題 #239 も PR #241 で修正・close 済み。
- 設計の migration step 8 に基づく旧 String-based `resolve_repo` / `resolve_repo_with` / `effective_ref` の撤去と公開 exports・テスト移行は PR #242 (`98e6c5e`) で squash merge 済み。PR #242 の最終 HEAD `ea7399e` では 22 CI jobs と 26 checks が成功。
- OpenSpec の `refactor-repository-path-identity` proposal/design/tasks/差分仕様は PR #243 (`e5ca7e1`) で archive 済み。canonical `core-operations` / `gui-diagnostics` / `managed-nix-bootstrap` を同期し、最終 HEAD `1130fda` の CI 22 jobs / 26 checks が成功。
- **意図的な制限**: upstream Nix の local flake parser が全 non-UTF-8 path を受理することまでは保証しない。GUI の AppleScript/pkexec による権限昇格は引き続き non-UTF-8 repo path を fail-closed で拒否する。
- 定期更新ワークフローのPR作成失敗時の診断と復旧案内は PR #245 (`c69f5f4`) で `develop` に squash merge 済み。Issue #240 のrepository/organization側PR作成権限は引き続き未解決。
- 更新ワークフローの再実行安全性: PR #246 (`a0907be`) を `develop` に squash merge 済み。nix-installer bump branch / 既存PR本文をforce-push・本文上書きから保護。manifest以外の差分、ハッシュ不一致、remote障害、非`develop` manual dispatchはfail-closed。最終HEAD `bd1ca2f` はCI 22/22ジョブ、26/26 checksが成功。
- CI follow-up: PR #247（installer lookup API 障害時の fail-closed）と PR #251（fork 同名 branch の誤認防止、閉鎖/マージ済みPR確認、push 前 preflight、Bats 回帰テスト）は `develop` にマージ済み。issue #240 の GitHub Actions による PR 作成の管理者側設定は未解決。
- リリース readiness: macOS Final Acceptance、production GUI updater activation の手動 gate は別途未完了。CI dependency-update の PR 作成権限問題は issue #240 で追跡中。既存 `bump/nix-installer-2.35.3` branch は Draft PR #244 として救済済み（release-cycle acceptance 未完了のためマージ禁止）。

## 完成済み

| 領域 | 内容 |
|------|------|
| Nix 基盤 | flake-parts / hosts / profiles / manifest / 3システム / CI 10+ジョブ |
| Rust core | actions / discovery / execution / diagnostics / manifest / repo / state / time / tool / lock / operations / process / bootstrap / self_update |
| CLI | native macOS/Linux adapter + experimental Windows launcher / WSL2 delegation |
| Tauri GUI | 診断 Status + First Run Wizard + 非同期コマンド + CSP + 状態機械 + Plan/Verify ボタン + `fix-path-env-rs` による macOS PATH 補正 |
| OpenSpec | `gui-normalization` / runtime hardening / managed source / release supply-chain / development workflow hardening 等を archive 済み。active change は下記「進行中」を参照 |

### gui-normalization（63/63 完了・PR #4 merge 済み）

- **Phase 0**: spec 整合
- **Phase 1**: Platform/Architecture/ConfigurationTarget 分離、`Manifest::validate`、`ToolResolver`、`RepoResolver`、structured error
- **Phase 2**: atomic `StateStore`、クロスプロセス flock ロック、apply/rollback の State 永続化
- **Phase 3**: repo-aware 操作（plan/apply/verify/rollback/upgrade/sync）+ CLI の core 委譲
- **Phase 4**: preflight、pinned nix-darwin bootstrap、nh 非依存 apply、権限/backup 設計
- **Phase 5**: 診断 API（`Diagnostics` / tool path/version / manifest 検証）
- **Phase 6**: desktop 非同期コマンド、CSP、opener 削除
- **Phase 7**: First Run Wizard（clone/config 生成/plan/confirm/apply/verify/resume）
- **Phase 8**: GUI E2E 計画 + action mapping 静的クロスチェック
- **Phase 9**: CI smoke（CLI/desktop）、Homebrew tap 分離、README/RELEASE 同期

### 追加で対応済み（gui-normalization 後）

| 項目 | PR |
|------|----|
| install.sh / bootstrap.sh の username 個人化（#1） | #5 merge 済み |
| config.toml 生成の冪等化 + username 空ガード（#2/#3） | #9 |
| Ready 画面 Plan/Verify ボタン（#13） | #6 |
| uninstall の副作用排除（#10） | #7 |
| archive-before-pr のドキュメント修正（当時のプロセス改善。2026-09-16 の workflow hardening で後続運用へ更新） | #8 |

### runtime-tool-resolution-hardening（実装完了・merge 済み #11）

P0-1〜P0-5 を 1 change に統合して実装。PR #11 (squash) で develop へ merge 済み。

- **P0-1 ToolResolver 強化**: `ToolSource` / `ResolvedTool` / `Toolchain` / `ToolchainError` 追加。8 段階の探索優先度（env → PATH → XDG state → Nix profile 群 → per-user → system profile → Homebrew）。`canonicalize` で symlink 解決。
- **P0-2 全操作の Toolchain 経由化**: `actions` / `operations` / `bootstrap` の全関数が `&Toolchain` 受け。`process` 系は `&str` → `&Path` へ型変更。
- **P0-3 Nix Health Check**: `NixHealth` struct 追加。`nix store ping` / `nix config show experimental-features` で実環境検証。
- **P0-4 Flakes 検出バグ修正**: `PreflightReport` を `{ nix_installed, flakes_enabled, git_installed }` へ分離。`nix config show` を使って正確に判定。
- **P0-5 install.sh / bootstrap.sh 探索統一**: `scripts/resolve-tools.sh` 新設。Rust 側と同一の探索順序。`tests/resolve-tools.bats` (11 ケース) で回帰テスト。
- **前提**: `fix-path-env-rs` 追加（macOS の Finder/Spotlight 起動時の PATH 欠損を補正）。
- **CI 再発防止**: `lint` job に "forbid raw tool spawns" step 追加。`tool.rs` / `cli/tests/` 以外での文字列リテラル spawn を禁止。
- **GUI 側**: `CachedToolchain` (`Mutex<Option<Toolchain>>`) を `tauri::State` で保持。
- **未完了**: macOS desktop build + Finder launch 実機検証は macOS Final Acceptance に統合。

### docs/release-checklist-and-tap-sync（merge 済み #12）

RELEASE.md のリリースチェックリスト再構築 + weekly workflow の権限修正。

### v2 P0/P1 + Manifest + profile + Release Metadata + GUI Dashboard (2026-08-18 merge 済み)

2026-08-18 に develop へ squash merge 済み (PR #43-#52)。詳細は各 archive 済み change を参照。

- **v2 P0/P1 (PR #43/#44/#45)**: MachineFacts / ConfigurationSource / archive 整備
- **Distribution Manifest (PR #46/#47)**: `schneeforge.toml` (schema 1 / profiles / systems) で旧 config.toml 置換
- **profile 選択の flake 注入 (PR #48/#49)**: flake input `profile` + `modules/profile-input.nix`、CLI `profile list/set/clear/show`
- **Release Metadata (PR #50)**: `schneeforge-release.json` parse/validate/fetch + CLI `source metadata`
- **GUI Dashboard §28 (PR #52/#53)**: core `dashboard.rs` + desktop `get_dashboard` + Dashboard card

### managed source 3 change + 初期化経路 unified (2026-08-20 merge 済み, develop a0bc0c5)

CLI / install.sh / GUI wizard の初期化経路が unified (v2 §7 完結)。

- **GUI profile 切替 (PR #56 / 0fddc8f + archive #58)**: core `ProfileList` / `set_selection`、desktop profile 操作、Dashboard profile 切替 UI
- **HOME env race 修正 (PR #57 / d6cd751)**: MachineFacts detect の env 差し込みで test race を解消
- **install.sh fresh 経路の managed source 化 (PR #59 / 77a4d20 + archive #61)**: release asset CLI → source init --tag pin → apply
- **GUI wizard の managed source 対応 (PR #60 / 60e2846 + archive #61)**: managed source を既定経路へ追加

### GUI source 更新 + test 隔離 + ドキュメント整備 + provenance (2026-08-21 merge 済み, develop d1f049a)

PR #62-#68 を sequential chain で merge。

- **GUI からの source 更新 (PR #62 / f0a880b + archive #68)**: `run_update` Tauri command +「ソース更新」ボタン
- **cli test の state/network 隔離 (PR #63 / a6621e2)**: XDG_STATE_HOME 隔離 + local origin 化
- **docs (PR #64-#66)**: STATUS / Final Acceptance / RELEASE checklist 更新
- **release asset provenance (PR #67 / a1fb376 + archive #68)**: `actions/attest-build-provenance` を追加

### v0.2.0-rc.7 release (2026-08-22)

**rc.7 を release 済み** (PR #77 / main f6a1f33 / tag v0.2.0-rc.7)。

- rc.6 は `attestations: write` 不足で release workflow が失敗し、rc.7 へ切り直し (PR #76)
- asset 6 個の CHECKSUMS 一致、provenance attestation subject を確認
- managed release source / `schneeforge-release.json` / SLSA provenance / CLI self-update を初同梱

### CLI 自己更新 self-update (2026-08-22 merge 済み, develop 653fc1f)

- `schneeforge self-update`: channel latest tag 解決 → release binary download → checksum verify → atomic replace
- core は純関数と effect を分離し hermetic test 化
- GUI 内自己更新は別 change。Step 1 Releases link は PR #81 で実装済み

### rc.7 後 follow-up (2026-08-23〜08-30)

- Homebrew tap を rc.7 へ更新 (`homebrew-tap#1`)
- RELEASE.md の tap 節を実態へ修正 (PR #80)
- GUI 自己更新 Step 1 Releases link button (PR #81)
- self-update UpToDate 誤表示 fix (PR #84)
- release attestation bundles 実装 PR #86 → archive/spec sync PR #87

### GUI 自己更新 Step 2 の設計判断確定 (2026-08-23)

- **鍵管理**: GitHub Actions secret + offline backup
- **Linux GUI**: updater 対象外
- **latest.json**: release workflow 自前生成
- **タイミング**: v0.3 で別 change

### 開発ワークフロー hardening（2026-09-16 archive 済み）

- topic → `develop` は squash merge、`release/*` → `main` と `main` → `develop` back-merge は merge commit に統一
- OpenSpec archive は実装 PR merge 後の separate `chore/archive-*` PR に統一
- `main` / `develop` の既存 diverged history は rewrite/force push せず、今後の ancestry を merge commit で維持
- `AGENTS.md` / `CONTRIBUTING.md` / `RELEASE.md` / OpenSpec workflow を同期

### CI critical-path optimization（2026-09-16 archive 済み）

- Rust required gate を `rust-quality` / `rust-build-smoke` の2 workerへ分割し、既存 required context `rust-check` は fail-closed aggregator として維持
- Linux desktop smoke は CLI sidecar と同じ release profile の `cargo check --release` に変更し、full DMG/Tauri build は required `release-artifact-check` に集約
- shadow `ci-required` を追加し、現行 required 7 contexts を fail-closed で集約（server-side branch protection は本 change では変更しない）
- Linux required `flake-check` は default `developer` profile を derivation evaluation、supported `minimal` profile を actual realization。product default は `developer` のまま
- baseline run #378: required critical path 479s / old `rust-check` 448s
- final measured run #397: current required critical path **327s（31.7%短縮）**、Rust runner total **443s**。目標 `<=359s` / `<=537.6s` をともに達成
- `flake-check` は 387s級のボトルネックから61sまで短縮。Terraform source build を毎PRのrequired Linux realizationから外しつつ、default developer evaluationは維持
- 実装 PR #90 と archive/spec-sync PR #92 はともに squash merge 済み

### macOS compatibility matrix（2026-09-16 archive 済み）

- stable compatibility lane: `macos-15` + Xcode 26.3、stable current/shipping lane: `macos-26` + Xcode 26.6
- `macos-check` は stable 2 laneをfail-closedで集約し、既存required contextsは変更していない
- `release-artifact-check` とtag releaseも `macos-26` + Xcode 26.6へpin
- Xcode 27はPR外のpreview canaryとして分離し、required/release dependencyには入れていない
- hosted runner が `macos-15-arm64` / `macos-26-arm64` であることも実runで確認済み
- latest-head run #428でrequired 7 contexts、`ci-required`、release artifact、stable 2 lane、`macos-check`が全てgreen
- old single-lane baseline 544sに対しstable 2 lane totalは約1227s（約2.26x）で、2.5x guard 1360s以内
- 実装 PR #93 と archive/spec-sync PR #94 はともに squash merge 済み

### Windows / WSL2 experimental backend（2026-09-18 merge / archive 済み）

- PR #96 で native Windows launcher + WSL2 delegation を実装し develop へ merge
- PR #98 で `add-windows-wsl2-platform` を archive + canonical spec sync
- PR #99 で Windows checkout 時の CRLF を `.gitattributes` で修正
- PR #100 で WSL delegation を `wsl.exe --exec` へ修正し shell-free argv contract を実境界で成立
- PR #101/#102 で real WSL2 canary harness と静的 contract を hardening
- real WSL2 canary は explicit selector / env selector / literal argv / delegated exit code を実 Windows→WSL2 で green 確認済み
- Windows release asset / coordinated self-update は initial scope 外で、experimental source-build 段階を維持


### macOS Managed Nix release lifecycle helper（2026-09-19 merge / real run 済み）

- PR #105 で manual-only / non-required の `macos-managed-nix-lifecycle.yml` と release-artifact lifecycle verifier を追加
- PR #109 で hosted macOS の synthetic `/nix` cleanup 判定を runtime/state remnants 基準へ修正
- PR #111 で flakes smoke を self-contained local flake に変更し、unauthenticated GitHub API rate limit 依存を除去
- production `develop@6bae1c21` から `v0.2.0-rc.7` を指定した workflow run #5 (`35435044077`) が success
- `macos-15-arm64` fresh host で release CLI checksum → Managed Nix install → receipt/ownership → store/local flake → doctor → `ExistingNixDetected` → uninstall → reinstall → final cleanup を実境界で確認
- これは CLI lifecycle の自動 evidence であり、Finder GUI / `install.sh` D8 / nix-darwin full bootstrap の manual Final Acceptance を置き換えない

### GUI self-update Step 2（2026-09-21 実装 merge 済み / production activation 未実施）

- PR #113 で macOS aarch64 向け Tauri 2 signed updater の実装準備を `develop` へ merge
- backend が pending update を保持し、`fetch_app_update` / `install_app_update` / progress event / restart を提供
- Dashboard は updater capability が有効な build のみ自動更新 button を表示し、GitHub Releases link を fallback として維持
- release pipeline は `SCHNEEFORGE_UPDATER_ACTIVATED=true` の場合だけ signed `.app.tar.gz` / `.sig` / `latest.json` を生成する staged activation
- PR #115 で updater signature を app version と暗号学的にbindし、runtime は signed version と endpoint announced version の一致を必須化（Tauri CLI 2.11.5+ / `requireSignedVersion=true`）
- production signing private key は Tauri build step のみに scope し、通常 PR/develop build は secret-free / updater-disabled
- **未完了**: macOS manual Final Acceptance、production key pair/secret/public-key provision、signed N→N+1 E2E、tampered artifact signature mismatch E2E
- 上記 activation gate 完了までは production updater を有効化せず、placeholder/test trust root は shipping しない

### Release/source fail-closed hardening + Managed Nix 2.35.2（2026-09-23〜09-30）

release/source/update 境界の重複実装と silent fallback を整理し、Managed Nix provider bump の実機相当 acceptance を pre-merge で閉じた。

- **SemVer / release metadata (#118-#121)**:
  - updater manifest / release metadata の release tag を strict SemVer として fail-closed 検証
  - release tag ordering を SemVer precedence 準拠へ修正し、巨大 numeric identifier / prerelease / build metadata を回帰テスト
  - core の tag selection / Dashboard update comparison / CLI self-update を共通 strict SemVer comparator へ集約
- **release channel fail-closed (#122/#129)**:
  - `stable` / `preview` 以外を stable へ暗黙 fallback しない
  - runtime channel は persisted free-form value ではなく release `SourceKind` から導出
- **managed source trust boundary (#123/#125/#127/#128/#130)**:
  - managed file cache を repository provenance + content digest に bind
  - missing state と corrupt/unreadable state を分離し、state-dependent effect 前に error を伝播
  - `managed=true` は immutable GitHub release source のみ許可し、mutable ref / kind-tag mismatch / unsupported remote を checkout fallback・network/cache effect 前に拒否
  - Diagnostics / Dashboard / source status / self-update も semantic corruption を未初期化扱いしない
- **2026-09-30 fail-closed follow-up (#138/#139)**:
  - checkout 型 `update()` の更新後 source 再検出 error を `None` へ変換せず伝播し、失敗時は既存 source/profile state を保持
  - `bootstrap-manifest.toml` の symlink 拒否を public `ManagedNix::load_from_repo()` 自体へ集約し、direct caller でも repository trust boundary を維持
  - #139 は #138 merge 後の `develop` を history rewrite 無しで topic branch に取り込み、latest-head run #701 の全 22 jobs green を確認して squash merge
- **upstream bump workflow hardening (#131)**:
  - `bootstrap-manifest.toml` 全書き換えを廃止し、専用 helper で version + 3 architecture SHA256 のみ更新
  - header comment / ordering / unrelated metadata を保持し、expected field の欠落・重複は fail-closed
- **Managed Nix provider 2.35.2 (#132)**:
  - NixOS/nix-installer `2.35.1 -> 2.35.2` を upstream diff / SLSA-verified bump / official asset SHA256 で評価
  - current pin: **2.35.2**
  - Linux x86_64 Docker full lifecycle（install / doctor / second-install rejection / uninstall / reinstall / repair）が green
  - Managed Nix E2E の installer version expectation は manifest 由来へ変更し、将来 bump の hard-code drift を除去
- **Managed Nix bump macOS acceptance (#133)**:
  - `bootstrap-manifest.toml` 等を変更する PR に限定した `macos-15` fresh-host acceptance workflow を追加
  - current branch の release CLI を Nix-less Apple Silicon runner 上で buildし、embedded manifestを使って install → receipt/ownership → store/local flake → doctor → `ExistingNixDetected` → uninstall → reinstall → final cleanup を自動検証
  - #132 の **2.35.2 branch binary** でも full lifecycle green を確認
  - published release tag を対象にする既存 manual lifecycle mode は維持

### Bootstrap / source-state fail-closed follow-up（2026-10-01〜10-03）

既存 OpenSpec の bootstrap / state / source safety 契約に対する audit を継続し、silent fallback と mutation 前検証漏れを修正した。

- **missing-Nix / flakes bootstrap (#141-#147)**:
  - missing Nix guidance を Managed Nix (`schneeforge nix install`) に統一し、legacy curl|sh guidance を除去
  - setup は flakes enable 後に再診断し、`nix-command` + `flakes` の両方が実効設定として確認できるまで apply へ進まない
  - Rust / install.sh / bootstrap.sh は実効 `nix config show experimental-features` を exact token で判定し、inspection failure は config mutation 前に fail-closed
  - `extra-experimental-features` で既存 feature を破壊せず、安全に newline を補って追記
- **read-only state/manifest surfaces (#142/#148/#150/#151)**:
  - CLI scan / Desktop Dashboard / CLI status・doctor / core verify が corrupt・semantic-invalid managed state を missing/unset/local fallback に変換しない
  - genuine missing local manifest の informational path は維持
- **Git/source classification and release update (#149/#152-#160)**:
  - Git branch/tag inspection error を detached/tagless 状態として扱わず、source init / sync / release update / deps warning まで error を伝播
  - apply / rollback 後も checkout source を保持し、Preview 等の release channel semantic を消さない
  - detached HEAD の複数 exact tags は ambiguous として拒否
  - release tag fetch failure は stale local tags へ fallback せず停止
  - release metadata は選択 repository に bind し、404 の legacy missing-asset 以外の fetch/validation error を fail-closed
  - release page version / repository URL、managed source revision、existing source-init state を canonical boundary で検証
- **state mutation / dependency update boundaries (#161-#163)**:
  - profile selection/clear は semantic-invalid managed state を上書きしない
  - deprecated `upgrade` は canonical `deps_update` safety boundary を経由
  - unmanaged Git checkout では Git が解決できない状態で source classification を省略して `nix flake update` へ進まない。Git 管理外 Local source は従来どおり Git 無しで更新可能
- `develop@42fcc900` で #163 を squash merge。run #801 は protected required 7 contexts、`ci-required`、`release-artifact-check`（DMG verify + mounted app `/nix/store` 非依存を含む）まで green。
- 2026-10-03 時点で open PR / active OpenSpec change は 0。コード上の既知 release blocker は無し。

## 進行中

| 項目 | 進捗 | 場所 |
|------|------|------|
| macOS Apple Silicon Final Acceptance | rc.7 の CLI lifecycle 自動化後も Finder GUI / install.sh 対話 / full bootstrap manual gate は未完了 | `docs/testing/macOS-final-acceptance-checklist.md` |
| GUI self-update Step 2 activation | 実装は merge 済み。production key provision / Final Acceptance / N→N+1・tamper E2E 完了まで disabled | `RELEASE.md`, `openspec/specs/gui-dashboard/spec.md`, `openspec/specs/release-supply-chain/spec.md` |
| DMG offline bundle 法務 ADR (issue #17) | ADR-0002 / OpenSpec は archive 済み。binary bundle / offline install 実装は弁護士確認後 | `docs/adr/0002-dmg-bundle-lgpl-redistribution.md`, `openspec/changes/archive/2026-09-17-add-dmg-offline-bundle-licensing/` |

## 既知のデグレ・機能漏れ（要対応）

### 高（Release Blocker）

現時点でコード上の既知 release blocker は無し。macOS Final Acceptance は release readiness gate として未完了。

### 中

| # | 問題 | 対応 |
|---|------|------|
| — | Dependabot alert #2: glib 0.18.5 (GHSA-wrw7-89jp-8q8g / RUSTSEC-2024-0429, medium) | Tauri v2 Linux → GTK3 0.18 → glib 0.18.5 経由。upstream stable release を monitor し、gtk3-rs stable 更新後に再評価。dismiss せず tracking 継続 |
| — | `main` と `develop` の Git history が diverge | **history rewrite しない**。次回 release から `release/*`→`main` と `main`→`develop` を merge commit 固定し、以後の ancestry を維持 |

### 低

| # | 問題 | 対応 |
|---|------|------|
| — | Windows release asset / coordinated self-update 未提供 | PR #96 initial scope外。launcher/helperを同一versionで手動用意するexperimental source-build段階。distribution/update設計をfollow-up changeで行う |
| — | バージョン文字列の同期（現在 `0.2.0-rc.7`） | 次回 release で RELEASE.md checklist に従い同期 |
| — | Intel macOS release asset 未提供 | `add-x86_64-darwin-support` を Windows/macOS compatibility 基盤後に検討 |

## 次の作業（推奨順）

1. **macOS Apple Silicon Final Acceptance の残り manual gate**
   - Finder pre-bootstrap / post-bootstrap GUI smoke
   - `install.sh` D8 `/dev/tty` 経路
   - nix-darwin apply 済み full uninstall ordering
   - 全 gate 完了後にのみ ADR-0001 を `Accepted` へ昇格
2. **GUI self-update Step 2 production activation**
   - Final Acceptance PASS 後に production updater key pair を生成し、private key/password を Actions secret + offline backupへ保管
   - public key を review して production config に固定
   - signed N→N+1 updater E2E と tampered artifact signature mismatch E2E を通してから `SCHNEEFORGE_UPDATER_ACTIVATED=true`
3. Phase 2/E follow-up
   - Windows release asset / coordinated launcher-helper update設計
   - Intel macOS release asset の検討
4. **issue #17**
   - LGPL-2.1 再配布条件の弁護士確認後に DMG offline bundle 実装を開始

※ issue #14/#15/#16/#91 は close 済み。#17 は法務確認待ち。

## 開発フロー

- Topic branch: `develop` → `feat|fix|refactor|docs|test|chore/*` → PR → `develop` (**squash merge**)
- Release: `develop` → `release/vX.Y.Z` → PR → `main` (**merge commit**) → tag → release workflow
- Back-merge: `main` → PR → `develop` (**merge commit**)。squash/rebase/force rewrite は使わない
- OpenSpec: change 作成 → proposal/design/spec/tasks → `openspec validate <id> --strict` → proposal approval → 実装 → `openspec validate --all --strict` → 実装 PR merge → `chore/archive-<id>` で archive + spec sync PR
- 品質ゲート: `cargo test` / `clippy` / `fmt` / `nix flake check` / OpenSpec strict validation
- Windows backend: `windows-2025` non-required laneでnative launcher compile/contract/smokeを確認し、Nix operational behaviorはWSL/Linux execution-sideで保持する
- branch protection required checks の変更は段階移行。新 aggregator を既存 required contexts と並行稼働させてから切り替える
- 手動 CLI 実行時は `XDG_STATE_HOME` を temp に向け、実 state を汚染しない
- 詳細: [CONTRIBUTING.md](../CONTRIBUTING.md) / [RELEASE.md](../RELEASE.md) / [Windows / WSL2 guide](./windows-wsl2.md)
