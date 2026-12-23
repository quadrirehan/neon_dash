import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Plays low-latency arcade sound effects and haptic feedback for Neon Dash.
/// Persists user mute preferences in SharedPreferences.
class FeedbackService {
  FeedbackService._();
  static final FeedbackService instance = FeedbackService._();

  static const _kSoundEnabled = 'sound_enabled';
  static const _kHapticsEnabled = 'haptics_enabled';

  late SharedPreferences _prefs;
  bool _initialized = false;

  AudioPool? _switchPool;
  AudioPool? _coinPool;
  AudioPool? _crashPool;
  AudioPool? _revivePool;

  final ValueNotifier<bool> soundEnabled = ValueNotifier<bool>(true);
  final ValueNotifier<bool> hapticsEnabled = ValueNotifier<bool>(true);

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    _prefs = await SharedPreferences.getInstance();
    soundEnabled.value = _prefs.getBool(_kSoundEnabled) ?? true;
    hapticsEnabled.value = _prefs.getBool(_kHapticsEnabled) ?? true;

    try {
      _switchPool = await AudioPool.create(
        source: AssetSource('audio/switch.wav'),
        maxPlayers: 3,
        playerMode: PlayerMode.lowLatency,
      );
      _coinPool = await AudioPool.create(
        source: AssetSource('audio/coin.wav'),
        maxPlayers: 4,
        playerMode: PlayerMode.lowLatency,
      );
      _crashPool = await AudioPool.create(
        source: AssetSource('audio/crash.wav'),
        maxPlayers: 2,
        playerMode: PlayerMode.lowLatency,
      );
      _revivePool = await AudioPool.create(
        source: AssetSource('audio/revive.wav'),
        maxPlayers: 2,
        playerMode: PlayerMode.lowLatency,
      );
    } catch (e) {
      debugPrint('FeedbackService audio init failed: $e');
    }
  }

  Future<void> toggleSound() async {
    final next = !soundEnabled.value;
    soundEnabled.value = next;
    await _prefs.setBool(_kSoundEnabled, next);
  }

  Future<void> toggleHaptics() async {
    final next = !hapticsEnabled.value;
    hapticsEnabled.value = next;
    await _prefs.setBool(_kHapticsEnabled, next);
  }

  void playSwitch() {
    if (hapticsEnabled.value) {
      HapticFeedback.selectionClick();
    }
    if (soundEnabled.value) {
      _switchPool?.start(volume: 0.45);
    }
  }

  void playCoin() {
    if (hapticsEnabled.value) {
      HapticFeedback.lightImpact();
    }
    if (soundEnabled.value) {
      _coinPool?.start(volume: 0.65);
    }
  }

  void playCrash() {
    if (hapticsEnabled.value) {
      HapticFeedback.heavyImpact();
    }
    if (soundEnabled.value) {
      _crashPool?.start(volume: 0.85);
    }
  }

  void playRevive() {
    if (hapticsEnabled.value) {
      HapticFeedback.mediumImpact();
    }
    if (soundEnabled.value) {
      _revivePool?.start(volume: 0.7);
    }
  }

  Future<void> dispose() async {
    await _switchPool?.dispose();
    await _coinPool?.dispose();
    await _crashPool?.dispose();
    await _revivePool?.dispose();
  }
}
