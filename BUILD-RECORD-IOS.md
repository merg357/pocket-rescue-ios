# pocket-rescue-ios — iOS Build Record

Stage: BUILDING (advanced from NOT STARTED on 2026-12-06, ios-port-push-daily first run).

Done 2026-12-06:
- Capacitor 7 project scaffolded in ~/workspace/appstore-apps/pocket-rescue-ios/ — www/ holds the app's shipped Android web core (byte copy; provenance in the port queue), capacitor.config.json set to the Android-matching bundle ID, package.json mirrors the HeartFund pattern (@capacitor 7.6.11).
- iOS platform generated: `cap add ios` ✔ (ios/App Xcode project present). SPM conversion follows the HeartFund pattern at first archive.
- Bundle ID registered in App Store Connect (see queue for resource ID).
- Private GitHub repo merg357/pocket-rescue-ios created (HTTP 201).

Next steps (next runs):
1. Bridge audit of the Android web core (AndroidBridge surface, iOS cuts per port audit — promo-code entry NEVER ships on iOS).
2. Icon set + 2–3 alternate icons baked for PPO.
3. App Store provisioning profile (fleet Distribution cert H6W82FWTPQ) + repo CI secrets; GitHub Actions signed archive → TestFlight.
4. Listing pack from the Play listing record; screenshots 1320×2868 from the real UI; submission prep via ASC API.
