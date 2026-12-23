import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:neon_dash/services/feedback_service.dart';
import '../game/neon_dash_game.dart';
import '../services/ad_service.dart';
import '../services/storage_service.dart';
import 'banner_ad_widget.dart';
import 'package:flutter/services.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final NeonDashGame _game;

  int _lastScore = 0;
  int _lastCoins = 0;
  bool _canRevive = false;
  bool _newBest = false;
  bool _coinsDoubled = false;
  bool _showShop = false;

  @override
  void initState() {
    super.initState();
    _game = NeonDashGame(
      initialSkinColor: StorageService.instance.selectedSkin.color,
      onGameOver: _handleGameOver,
      onStateChanged: () {
        if (!mounted) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() {});
        });
      },
    );
  }

  Future<void> _handleGameOver(
    int score,
    int coinsThisRun,
    bool canRevive,
  ) async {
    final isNewBest = await StorageService.instance.saveScore(score);
    await StorageService.instance.addCoins(coinsThisRun);
    if (!mounted) return;
    setState(() {
      _lastScore = score;
      _lastCoins = coinsThisRun;
      _canRevive = canRevive;
      _newBest = isNewBest;
      _coinsDoubled = false;
    });
  }

  void _startFreshRun() {
    setState(() {
      _showShop = false;
      _coinsDoubled = false;
    });
    _game.startNewGame();
  }

  void _playAgainWithInterstitialCheck() {
    AdService.instance.maybeShowInterstitialOnGameOver(
      onDone: () {
        if (mounted) _startFreshRun();
      },
    );
  }

  void _watchAdToRevive() {
    AdService.instance.showRewardedAd(
      onRewardEarned: () {
        if (!mounted) return;
        _game.revivePlayer();
      },
      onUnavailable: () {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ad not ready yet. Try again shortly.')),
        );
      },
    );
  }

  void _watchAdToDoubleCoins() {
    if (_coinsDoubled || _lastCoins <= 0) return;
    AdService.instance.showRewardedAd(
      onRewardEarned: () async {
        await StorageService.instance.addCoins(_lastCoins);
        if (!mounted) return;
        setState(() {
          _coinsDoubled = true;
          _lastCoins *= 2;
        });
      },
      onUnavailable: () {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ad not ready yet. Try again shortly.')),
        );
      },
    );
  }

  Future<void> _buyOrEquipSkin(PlayerSkin skin) async {
    final storage = StorageService.instance;
    if (storage.isSkinUnlocked(skin.id)) {
      await storage.selectSkin(skin.id);
      _game.setSkinColor(skin.color);
      FeedbackService.instance.playRevive();
      setState(() {});
      return;
    }

    final bought = await storage.spendCoins(skin.cost);
    if (!bought) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Not enough coins yet!')),
      );
      return;
    }

    await storage.unlockSkin(skin.id);
    await storage.selectSkin(skin.id);
    _game.setSkinColor(skin.color);
    FeedbackService.instance.playRevive();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final storage = StorageService.instance;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBackPressed();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0E21),
        body: Stack(
          children: [
            // Live Flame game canvas.
            GameWidget(game: _game),

            // Active gameplay HUD (minimal, no banner ad to prevent mis-taps).
            if (_game.status == GameStatus.playing ||
                _game.status == GameStatus.paused)
              SafeArea(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${_game.score}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color:
                                const Color(0xFFFFC400).withValues(alpha: 0.7),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.monetization_on,
                              color: Color(0xFFFFC400),
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${_game.coinsThisRun}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            if (_game.status == GameStatus.paused) _buildPauseOverlay(),

            // Home Menu Overlay.
            if (_game.status == GameStatus.menu && !_showShop)
              _buildMenuOverlay(storage),

            // Skin Shop Overlay.
            if (_game.status == GameStatus.menu && _showShop)
              _buildShopOverlay(storage),

            // Game Over Overlay.
            if (_game.status == GameStatus.gameOver)
              _buildGameOverOverlay(storage),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuOverlay(StorageService storage) {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _statPill(Icons.emoji_events, '${storage.highScore}',
                    Colors.cyanAccent),
                _statPill(Icons.monetization_on, '${storage.coins}',
                    const Color(0xFFFFC400)),
              ],
            ),
          ),
          const Spacer(),
          const Text(
            'NEON DASH',
            style: TextStyle(
              color: Colors.white,
              fontSize: 44,
              fontWeight: FontWeight.w900,
              letterSpacing: 4,
              shadows: [
                Shadow(color: Color(0xFF00E5FF), blurRadius: 22),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Tap left/right or swipe to dodge',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 36),
          ElevatedButton(
            onPressed: _startFreshRun,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00E5FF),
              foregroundColor: const Color(0xFF0A0E21),
              padding: const EdgeInsets.symmetric(horizontal: 54, vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(32),
              ),
            ),
            child: const Text(
              'PLAY',
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 2),
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => setState(() => _showShop = true),
            icon: const Icon(Icons.palette_outlined, color: Colors.white),
            label: const Text('SKINS', style: TextStyle(color: Colors.white)),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
            ),
          ),
          const Spacer(),
          const BannerAdWidget(),
        ],
      ),
    );
  }

  Widget _buildShopOverlay(StorageService storage) {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () => setState(() => _showShop = false),
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                ),
                const Text(
                  'SKINS',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
                _statPill(Icons.monetization_on, '${storage.coins}',
                    const Color(0xFFFFC400)),
              ],
            ),
          ),
          Expanded(
            child: GridView.count(
              padding: const EdgeInsets.all(24),
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              children: PlayerSkin.catalog.map((skin) {
                final unlocked = storage.isSkinUnlocked(skin.id);
                final selected = storage.selectedSkinId == skin.id;
                return InkWell(
                  onTap: () => _buyOrEquipSkin(skin),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF141838).withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected ? skin.color : Colors.white24,
                        width: selected ? 2.5 : 1,
                      ),
                    ),
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: skin.color,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: skin.color.withValues(alpha: 0.55),
                                blurRadius: 16,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          skin.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          selected
                              ? 'EQUIPPED'
                              : unlocked
                                  ? 'TAP TO EQUIP'
                                  : '${skin.cost} COINS',
                          style: TextStyle(
                            color:
                                selected ? skin.color : const Color(0xFFFFC400),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const BannerAdWidget(),
        ],
      ),
    );
  }

  Widget _buildGameOverOverlay(StorageService storage) {
    return Container(
      color: Colors.black.withValues(alpha: 0.58),
      child: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 28),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF141838),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _newBest ? 'NEW BEST!' : 'GAME OVER',
                    style: TextStyle(
                      color: _newBest ? const Color(0xFFFFC400) : Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _resultStat('SCORE', '$_lastScore'),
                      _resultStat('BEST', '${storage.highScore}'),
                      _resultStat('COINS', '+$_lastCoins'),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (_canRevive) ...[
                    ValueListenableBuilder<bool>(
                      valueListenable: AdService.instance.isRewardedReady,
                      builder: (_, ready, __) => SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: ready ? _watchAdToRevive : null,
                          icon: const Icon(Icons.play_circle_fill),
                          label: Text(
                            ready ? 'REVIVE (WATCH AD)' : 'LOADING AD...',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFF2A85),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (!_coinsDoubled && _lastCoins > 0) ...[
                    ValueListenableBuilder<bool>(
                      valueListenable: AdService.instance.isRewardedReady,
                      builder: (_, ready, __) => SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: ready ? _watchAdToDoubleCoins : null,
                          icon: const Icon(
                            Icons.monetization_on,
                            color: Color(0xFFFFC400),
                          ),
                          label: const Text(
                            '2X COINS (WATCH AD)',
                            style: TextStyle(color: Color(0xFFFFC400)),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFFFFC400)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _playAgainWithInterstitialCheck,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00E5FF),
                        foregroundColor: const Color(0xFF0A0E21),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'PLAY AGAIN',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            const BannerAdWidget(),
          ],
        ),
      ),
    );
  }

  Widget _statPill(IconData icon, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultStat(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.6),
            fontSize: 12,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }

  Future<void> _handleBackPressed() async {
    if (_game.status == GameStatus.menu && _showShop) {
      setState(() => _showShop = false);
    } else if (_game.status == GameStatus.playing) {
      _game.pauseGame();
    } else if (_game.status == GameStatus.paused) {
      _game.resumeGame();
    } else if (_game.status == GameStatus.gameOver) {
      _game.returnToMenu();
    } else {
      final exit = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF141838),
          title: const Text('Exit Game?'),
          content: const Text('Do you want to close Neon Dash?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('CANCEL'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('EXIT',
                  style: TextStyle(color: Color(0xFFFF2A85))),
            ),
          ],
        ),
      );
      if (exit == true) {
        SystemNavigator.pop();
      }
    }
  }

  Widget _buildPauseOverlay() {
    return Container(
      color: Colors.black.withValues(alpha: 0.6),
      child: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 36),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF141838),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: const Color(0xFF00E5FF).withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'PAUSED',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: FeedbackService.instance.soundEnabled,
                    builder: (_, on, __) => IconButton(
                      onPressed: FeedbackService.instance.toggleSound,
                      icon: Icon(
                        on ? Icons.volume_up : Icons.volume_off,
                        color: on ? const Color(0xFF00E5FF) : Colors.white54,
                        size: 45,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ValueListenableBuilder<bool>(
                    valueListenable: FeedbackService.instance.hapticsEnabled,
                    builder: (_, on, __) => IconButton(
                      onPressed: FeedbackService.instance.toggleHaptics,
                      icon: Icon(
                        on ? Icons.vibration : Icons.mobile_off,
                        color: on ? const Color(0xFF00E5FF) : Colors.white54,
                        size: 40,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _game.resumeGame,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00E5FF),
                    foregroundColor: const Color(0xFF0A0E21),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('RESUME',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _game.returnToMenu,
                  style: OutlinedButton.styleFrom(
                    side:
                        BorderSide(color: Colors.white.withValues(alpha: 0.4)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('MAIN MENU',
                      style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
