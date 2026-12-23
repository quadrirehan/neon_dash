import 'dart:io';

/// Central configuration for Google AdMob IDs.
/// Currently populated with Google's official demo/test ad unit IDs so you can
/// safely run and test without risking invalid traffic violations.
///
/// BEFORE PUBLISHING:
/// Replace these strings with your live AdMob Ad Unit IDs (format: ca-app-pub-xxx/yyy)
/// from https://apps.admob.com/
class AdConfig {
  AdConfig._();

  /// Toggle to `true` when building your final production store release.
  static const bool useProductionAds = false;

  // Official Google Mobile Ads Test Ad Unit IDs:
  // Android: https://developers.google.com/admob/android/test-ads
  // iOS: https://developers.google.com/admob/ios/test-ads
  static String get bannerAdUnitId {
    if (Platform.isAndroid) {
      return useProductionAds
          ? 'YOUR_ANDROID_BANNER_AD_UNIT_ID'
          : 'ca-app-pub-3940256099942544/6300978111';
    } else if (Platform.isIOS) {
      return useProductionAds
          ? 'YOUR_IOS_BANNER_AD_UNIT_ID'
          : 'ca-app-pub-3940256099942544/2934735716';
    }
    throw UnsupportedError('Unsupported platform for AdMob');
  }

  static String get interstitialAdUnitId {
    if (Platform.isAndroid) {
      return useProductionAds
          ? 'YOUR_ANDROID_INTERSTITIAL_AD_UNIT_ID'
          : 'ca-app-pub-3940256099942544/1033173712';
    } else if (Platform.isIOS) {
      return useProductionAds
          ? 'YOUR_IOS_INTERSTITIAL_AD_UNIT_ID'
          : 'ca-app-pub-3940256099942544/4411468910';
    }
    throw UnsupportedError('Unsupported platform for AdMob');
  }

  static String get rewardedAdUnitId {
    if (Platform.isAndroid) {
      return useProductionAds
          ? 'YOUR_ANDROID_REWARDED_AD_UNIT_ID'
          : 'ca-app-pub-3940256099942544/5224354917';
    } else if (Platform.isIOS) {
      return useProductionAds
          ? 'YOUR_IOS_REWARDED_AD_UNIT_ID'
          : 'ca-app-pub-3940256099942544/1712485313';
    }
    throw UnsupportedError('Unsupported platform for AdMob');
  }

  /// Balanced frequency capping rules for interstitial ads.
  static const int runsBetweenInterstitials = 3;
  static const Duration interstitialCooldown = Duration(seconds: 60);
}
