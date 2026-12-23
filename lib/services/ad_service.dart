import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../config/ad_config.dart';

/// Singleton service that preloads and manages Banner, Interstitial, and
/// Rewarded ads with balanced frequency capping so players don't churn.
class AdService {
  AdService._();
  static final AdService instance = AdService._();

  InterstitialAd? _interstitialAd;
  RewardedAd? _rewardedAd;

  bool _isInterstitialLoading = false;
  bool _isRewardedLoading = false;
  bool _initialized = false;

  int _gameOverCount = 0;
  DateTime? _lastInterstitialShownAt;

  final ValueNotifier<bool> isRewardedReady = ValueNotifier<bool>(false);

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    await MobileAds.instance.initialize();
    loadInterstitialAd();
    loadRewardedAd();
  }

  /// Creates and returns a new fixed-size BannerAd. Caller is responsible for
  /// calling `dispose()` on the returned ad when its widget unmounts.
  BannerAd createBannerAd({
    required void Function(BannerAd ad) onLoaded,
    void Function(LoadAdError error)? onFailed,
  }) {
    final banner = BannerAd(
      adUnitId: AdConfig.bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) => onLoaded(ad as BannerAd),
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          debugPrint('BannerAd failed to load: ${error.message}');
          onFailed?.call(error);
        },
      ),
    );
    banner.load();
    return banner;
  }

  void loadInterstitialAd() {
    if (_isInterstitialLoading || _interstitialAd != null) return;
    _isInterstitialLoading = true;

    InterstitialAd.load(
      adUnitId: AdConfig.interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isInterstitialLoading = false;
        },
        onAdFailedToLoad: (error) {
          _interstitialAd = null;
          _isInterstitialLoading = false;
          debugPrint('InterstitialAd failed to load: ${error.message}');
        },
      ),
    );
  }

  /// Records a completed run and displays an interstitial only when both the
  /// run-count cap and minimum cooldown have been satisfied.
  void maybeShowInterstitialOnGameOver({VoidCallback? onDone}) {
    _gameOverCount++;
    final cooldownPassed = _lastInterstitialShownAt == null ||
        DateTime.now().difference(_lastInterstitialShownAt!) >=
            AdConfig.interstitialCooldown;

    final shouldShow =
        _gameOverCount % AdConfig.runsBetweenInterstitials == 0 &&
            cooldownPassed &&
            _interstitialAd != null;

    if (!shouldShow) {
      if (_interstitialAd == null) loadInterstitialAd();
      onDone?.call();
      return;
    }

    final ad = _interstitialAd!;
    _interstitialAd = null;
    _lastInterstitialShownAt = DateTime.now();

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadInterstitialAd();
        onDone?.call();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        loadInterstitialAd();
        debugPrint('InterstitialAd failed to show: ${error.message}');
        onDone?.call();
      },
    );
    ad.show();
  }

  void loadRewardedAd() {
    if (_isRewardedLoading || _rewardedAd != null) return;
    _isRewardedLoading = true;
    isRewardedReady.value = false;

    RewardedAd.load(
      adUnitId: AdConfig.rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _isRewardedLoading = false;
          isRewardedReady.value = true;
        },
        onAdFailedToLoad: (error) {
          _rewardedAd = null;
          _isRewardedLoading = false;
          isRewardedReady.value = false;
          debugPrint('RewardedAd failed to load: ${error.message}');
        },
      ),
    );
  }

  /// Displays a rewarded video ad. `onRewardEarned` fires only after the user
  /// watches enough of the ad to earn the reward.
  void showRewardedAd({
    required VoidCallback onRewardEarned,
    VoidCallback? onClosed,
    VoidCallback? onUnavailable,
  }) {
    final ad = _rewardedAd;
    if (ad == null) {
      loadRewardedAd();
      onUnavailable?.call();
      return;
    }

    _rewardedAd = null;
    isRewardedReady.value = false;
    bool earned = false;

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadRewardedAd();
        if (earned) onRewardEarned();
        onClosed?.call();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        loadRewardedAd();
        debugPrint('RewardedAd failed to show: ${error.message}');
        onUnavailable?.call();
      },
    );

    ad.show(
      onUserEarnedReward: (_, __) {
        earned = true;
      },
    );
  }

  void dispose() {
    _interstitialAd?.dispose();
    _rewardedAd?.dispose();
    isRewardedReady.dispose();
  }
}
