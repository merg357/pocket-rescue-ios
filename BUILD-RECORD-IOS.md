# pocket-rescue-ios — iOS Build Record

Stage: BUILDING (CI compile-proof GREEN; signed build pending the ASC app record).

## 2026-12-07 (ios-port-push-daily)
- Core REPLACED with the shipped Android v1.2.0 asset (app-src-v12) — the Dec-6 scaffold held the stale v1.0 core. iOS cuts applied to the iOS copy only: promo-code entry REMOVED (both entry blocks + redeemPromo/promoGuard/setPromoGuard + wiring + the LSPROMO grant read pinned off; Jim's 2026-12-02 ruling), store wording Google Play → App Store. Patched core JS syntax-verified (node --check).
- Native bridge (new): PocketBridgePlugin.swift + StoreKitManager.swift — BillingBridge {getState, buy, restore} backed by StoreKit 2 product `pro_unlock` ($0.99 non-consumable), state pushed via __onBilling in the core's exact shape {owned, status, price, debug}; Android alarm surface {scheduleAlarm, cancelAlarm, notifStatus, requestNotifs, setSubScreen} backed by UNUserNotificationCenter (cert-expiry reminders). ViewController registers the plugin; storyboard class set.
- Project regenerated as Capacitor 7 + SPM (was a CocoaPods scaffold), deployment target iOS 15.0, version 1.2 (3).
- Real icon (Play listing icon-512 upscaled to 1024) + 2 hue-variant alternate icons baked (AppIconAlt1/Alt2, PPO-ready) + branded splash.
- App Store provisioning profile created via ASC API: "Pocket Rescue App Store" 047eb007-5d69-4ee4-b73f-376f00b5a5c2 (ACTIVE), saved in the apple goal hidden_files.
- GitHub repo merg357/pocket-rescue-ios pushed; all 7 CI secrets set; compile-proof runs 47832848048 (fail: iOS 14 target vs StoreKit 2) → 47833577327 SUCCESS after the iOS 15.0 bump.
- Pricing: FREE + $0.99 pro_unlock IAP (Play parity). Next: ASC app record (web UI) → StoreKit product + signed CI build → TestFlight → listing pack/screenshots → submit.
