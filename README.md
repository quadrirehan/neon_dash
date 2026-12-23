# Neon Dash — Flutter & Flame Mobile Game with AdMob

**Neon Dash** is a ready-to-run hyper-casual 3-lane arcade game built with [Flutter](https://docs.flutter.dev/cookbook/plugins/google-mobile-ads), [Flame `^1.38.2`](https://pub.dev/packages/flame), and [Google Mobile Ads `^9.3.0`](https://pub.dev/packages/google_mobile_ads). It requires zero external sprite assets—everything is rendered procedurally with neon vector graphics and particle bursts.

## Built-in Features
- **Controls:** Tap left/right half of the screen or swipe horizontally to switch lanes.
- **Monetization (Balanced Ad Strategy):**
  - **Rewarded Ads:** Optional **Revive** (once per run) and **2x Coins** on Game Over.
  - **Interstitial Ads:** Shown on Game Over with a frequency cap (every 3rd run + 60-second cooldown).
  - **Banner Ads:** Anchored on the Menu, Skin Shop, and Game Over screens only—hidden during active gameplay to prevent accidental taps.
- **Progression:** Persistent high score, coin bank, and 4 unlockable neon skins saved locally with `shared_preferences`.

## Quick Start (Android & iOS)
1. Create a fresh Flutter project to generate platform folders (`android/` and `ios/`):
   ```bash
   flutter create neon_dash
   cd neon_dash
   ```
2. Copy `pubspec.yaml` and the `lib/` folder from this bundle into your new `neon_dash/` project, overwriting defaults.
3. Add your AdMob App IDs:
   - **Android:** Paste the `<meta-data>` tag from `config_snippets/android_manifest_snippet.xml` inside `<application>` in `android/app/src/main/AndroidManifest.xml`.
   - **iOS:** Paste the keys from `config_snippets/ios_info_plist_snippet.xml` inside `<dict>` in `ios/Runner/Info.plist`.
4. Install packages and run on a device or emulator/simulator:
   ```bash
   flutter pub get
   flutter run
   ```

## Test Ad IDs Included
All IDs in `lib/config/ad_config.dart` and `config_snippets/` are Google's official sample/test IDs:
- Android docs: https://developers.google.com/admob/android/test-ads
- iOS docs: https://developers.google.com/admob/ios/test-ads
- Quick-start guide: https://developers.google.com/admob/flutter/quick-start

## Going Live Checklist
1. Create an [AdMob account](https://developers.google.com/admob/flutter/quick-start) and register separate **Android** and **iOS** apps.
2. Replace the sample App IDs in `AndroidManifest.xml` and `Info.plist` with your live App IDs (`~` separator).
3. In `lib/config/ad_config.dart`, fill in your live Banner, Interstitial, and Rewarded Ad Unit IDs (`/` separator) and set `useProductionAds = true`.
4. Publish `app-ads.txt` on your developer website before store launch.
