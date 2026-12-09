# Change: 署名不要のSwift/iOS/Flutter開発環境
## Why
既存Flutter templateはFlutter/Dart/JDKのみ。Apple native buildを再現可能にする。
## What Changes
独立SwiftPM/iOS fixtureとFlutter Darwin opt-in、SDK/lock固定、Simulator compileと未署名iphoneos compile/linkを分離。A01 canonical toolchain contractに依存する。
## Impact
apple-development-environment delta、templates/devShells/test fixtures。Apple Developer証明書・profile・物理端末・IPA/配布なし。既存Linux/WSL templateを保持。新規OSS個別承認。
