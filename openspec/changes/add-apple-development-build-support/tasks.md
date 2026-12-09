# Tasks (A01 only; pending approval)
## 0. Approval
- [ ] 0.1 最新HEAD individual/all strict・既存CI・個別proposal承認・レビュー条件を確認する。
- [ ] 0.2 標準Apple toolchainの実行環境/上限を確定。xcodes等の個別OSS採用は別change。
## 1. Core and CLI
- [ ] 1.1 Apple toolchain selection/result modelをCoreに追加。既存ToolResolver探索順序とWindows委譲を不変に保つ。
- [ ] 1.2 process-local DEVELOPER_DIR、絶対パス、明示pin不一致/競合/曖昧、missing SDK/runtime、unsupported host、timeout/output capをfixtureで検証。
- [ ] 1.3 CLI human/JSON診断をthin adapterで公開し、global設定・license・installation・Apple loginを変更しない。GUIは別change。
- [ ] 1.4 native ARM64 macOSで2 toolchain/2 projectの並行選択とglobal状態不変を確認。複数toolchainが無ければ未確認。
## 2. Acceptance
- [ ] 2.1 既存全CI/CodeQL、native evidence、negative tests、rollback、独立レビューを確認。
- [ ] 2.2 利用ガイド・STATUS・実装PRを統合。別archive PRでcanonical spec同期。
A02/A03/A04–A07/C01–C11はdesignの追跡対象のみ。下流完了をA01 archive条件としない。署名・配布非対象。
