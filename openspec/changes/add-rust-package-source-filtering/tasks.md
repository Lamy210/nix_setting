## 0. Proposal and approval
- [ ] 0.1 個別/all strict、canonicalと#332/#342/#343/#359の整合、提案レビュー/承認。
- [ ] 0.2 固定nixpkgs API、全入力参照棚卸し、比較harness/隔離・予算/停止条件を確認。

## 1. Candidate implementation
- [ ] 1.1 CLI/desktopの保守的fileset候補とfull-source fallbackを隔離harnessに実装する。製品既定は変更しない。
- [ ] 1.2 source/derivation identityの正負例、参照fixture欠落、lock/sidecar変更の伝播をテストする。
- [ ] 1.3 既存sandbox Cargo tests、Desktop build/sidecar、各OS/配布gateの非回帰を実証する。

## 2. Comparison and adoption
- [ ] 2.1 承認済み予算で予備計測、同条件各10成功run以上の正式比較。不足・費用unknownを明記する。
- [ ] 2.2 独立reviewとGo/No-Go/Defer、rollback証拠を記録する。
- [ ] 2.3 Goの場合に限り別実装PRで既定sourceを変更し全CIを確認する。

## 3. Lifecycle
- [ ] 3.1 採用/Deferの記録後に実装範囲をreviewし、別archive PRでcanonical同期。未実施を完了扱いしない。
