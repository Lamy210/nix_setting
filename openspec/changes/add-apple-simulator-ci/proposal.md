# Change: 署名不要のApple Simulator CI
## Why
native buildとSimulator testの受入を分離し、既存macOS CIの混雑と権限を悪化させない。
## What Changes
専用Simulator lease、実行結果・xcresult、non-required canary、build-for-testing/test-without-buildingを検証。
## Impact
apple-development-environment / development-workflow。A01/A02 canonical依存。既存required/preview/DMG不変。Apple Developer署名・配布・物理端末なし。
