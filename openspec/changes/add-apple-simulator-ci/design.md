## Design
当初manual non-required、関連PRへの追加は別承認。予備上限1 run同時、各job30分、1条件1–3回、外部費用0円案。正式計測各条件10成功は別承認。GitHub-hosted ARM64、contents:read、persist-credentials:false、secretなし。既存requiredを優先。macOS15/26 pinned Xcode compile、current stable native boot/test、preview独立。runtime/device availableをJSONで選択、専用UDID/lease、bootstatus timeout、固有DerivedData/xcresult、finally cleanup（所有対象のみ）。test count>0、実assertion、result hash、同じSDK/arch/configのxctestrunだけ再利用。missing/zero/timeoutはnon-success。容量不足/権限/予算超過で停止。古いSimulator・global設定を変更しない。
## Rollback
任意canaryのみ停止/revert、既存CIを保持。required化・Xcode pin移行は別change。
