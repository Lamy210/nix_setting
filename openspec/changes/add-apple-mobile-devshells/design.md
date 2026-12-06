## Design
Nixは補助ツールのみ、Xcode/SDK/runtimeはhost提供。Flutter SDK/Dartを整合し、pubspec.lock・Package.resolvedを独立管理。SwiftPM優先候補、CocoaPods必要時はPodfile.lock/Gemfile.lockと別fixture。rootなしコピー、network/secretなしの最小fixture、Xcode build/SDK/archを記録。SDK versionとdeployment targetを分離。Simulator buildはOS標準ad-hoc処理を許容、iphoneos compile/linkは開発者署名なし。署名必須pluginはunsupported/failed、実機起動を主張しない。標準CLI基準、XcodeGen/FVM等は個別評価。
## Rollback
opt-in shell/templateをrevert、既存lockと利用者データを保持。A01の受入とarchive後に実装。予算/runner上限未承認ならnative実行はDefer。
