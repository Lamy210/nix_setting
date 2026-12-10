# Change: Appleビルド高速化・AI・remote buildの評価契約
## Why
P1/P2候補を無条件採用せず、標準Apple toolchainと比較する。
## What Changes
個別評価契約とdecision record。Compilation Cache、SwiftPM/pub cache、DerivedData、Tuist/XcodeGen、MobileBuildMCP、Xcode 27、追加template、remote Macを個別changeに分離。
## Impact
apple-development-environment。既存nix-tooling-adoptionとdevelopment-workflowを保持。これは評価契約の実装であり候補導入の承認ではない。Apple Developer署名・配布なし。
