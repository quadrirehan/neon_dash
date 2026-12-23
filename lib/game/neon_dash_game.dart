import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:neon_dash/services/feedback_service.dart';

enum GameStatus { menu, playing, paused, gameOver }

/// Core Flame game engine for Neon Dash: a 3-lane hyper-casual arcade dodger.
/// Uses procedural vector rendering so it runs with zero external sprite assets.
class NeonDashGame extends FlameGame with TapCallbacks, HorizontalDragDetector {
  NeonDashGame({
    required this.onGameOver,
    required this.onStateChanged,
    Color initialSkinColor = const Color(0xFF00E5FF),
  }) : _skinColor = initialSkinColor;

  final void Function(int score, int coinsThisRun, bool canRevive) onGameOver;
  final VoidCallback onStateChanged;

  static const int laneCount = 3;

  final Random _rng = Random();
  Color _skinColor;

  GameStatus status = GameStatus.menu;
  int score = 0;
  int coinsThisRun = 0;
  bool reviveUsedThisRun = false;

  int _playerLane = 1;
  double _playerX = 0;
  double _playerY = 0;
  double _targetX = 0;
  double _playerRadius = 22;
  double _invincibleTimer = 0;

  double _scrollSpeed = 300;
  double _spawnTimer = 0;
  double _distanceAccumulator = 0;
  double _gridOffset = 0;
  double _dragDeltaX = 0;

  final List<_Obstacle> _obstacles = [];
  final List<_Coin> _coins = [];
  final List<_Particle> _particles = [];

  void setSkinColor(Color color) {
    _skinColor = color;
  }

  double get _laneWidth => size.x / laneCount;
  double _laneCenterX(int lane) => _laneWidth * lane + _laneWidth / 2;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _repositionPlayer(snap: true);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _repositionPlayer(snap: true);
  }

  void _repositionPlayer({bool snap = false}) {
    if (size.x == 0 || size.y == 0) return;
    _targetX = _laneCenterX(_playerLane);
    _playerY = size.y * 0.78;
    _playerRadius = min(26, _laneWidth * 0.22);
    if (snap) _playerX = _targetX;
  }

  void startNewGame() {
    status = GameStatus.playing;
    score = 0;
    coinsThisRun = 0;
    reviveUsedThisRun = false;
    _playerLane = 1;
    _scrollSpeed = 320;
    _spawnTimer = 0.6;
    _distanceAccumulator = 0;
    _invincibleTimer = 0;
    _obstacles.clear();
    _coins.clear();
    _particles.clear();
    _repositionPlayer(snap: true);
    FeedbackService.instance.playRevive();
    onStateChanged();
  }

  void revivePlayer() {
    FeedbackService.instance.playRevive();
    if (reviveUsedThisRun) return;
    reviveUsedThisRun = true;
    status = GameStatus.playing;
    _invincibleTimer = 2.4;
    // Clear nearby obstacles so the player gets a fair second chance.
    _obstacles.removeWhere((o) => o.y > _playerY - 260);
    _spawnBurst(_playerX, _playerY, _skinColor, count: 22);
    onStateChanged();
  }

  void moveLeft() {
    if (status != GameStatus.playing) return;
    if (_playerLane > 0) {
      _playerLane--;
      _targetX = _laneCenterX(_playerLane);
      FeedbackService.instance.playSwitch();
    }
  }

  void moveRight() {
    if (status != GameStatus.playing) return;
    if (_playerLane < laneCount - 1) {
      _playerLane++;
      _targetX = _laneCenterX(_playerLane);
      FeedbackService.instance.playSwitch();
    }
  }

  void pauseGame() {
    if (status != GameStatus.playing) return;
    status = GameStatus.paused;
    onStateChanged();
  }

  void resumeGame() {
    if (status != GameStatus.paused) return;
    status = GameStatus.playing;
    onStateChanged();
  }

  void returnToMenu() {
    status = GameStatus.menu;
    _obstacles.clear();
    _coins.clear();
    _particles.clear();
    onStateChanged();
  }

  @override
  void onTapDown(TapDownEvent event) {
    if (status != GameStatus.playing) return;
    final tapX = event.localPosition.x;
    if (tapX < size.x / 2) {
      moveLeft();
    } else {
      moveRight();
    }
  }

  @override
  void onHorizontalDragStart(DragStartInfo info) {
    _dragDeltaX = 0;
  }

  @override
  void onHorizontalDragUpdate(DragUpdateInfo info) {
    _dragDeltaX += info.delta.global.x;
    if (_dragDeltaX > 36) {
      moveRight();
      _dragDeltaX = 0;
    } else if (_dragDeltaX < -36) {
      moveLeft();
      _dragDeltaX = 0;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    final clampedDt = dt.clamp(0.0, 0.05);

    // Subtle moving background grid even on menu.
    _gridOffset = (_gridOffset + (_scrollSpeed * 0.45) * clampedDt) % 64;

    // Update particles regardless of status.
    for (int i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.life -= clampedDt;
      if (p.life <= 0) {
        _particles.removeAt(i);
        continue;
      }
      p.x += p.vx * clampedDt;
      p.y += p.vy * clampedDt;
      p.vy += 180 * clampedDt;
    }

    if (status != GameStatus.playing) return;

    // Smooth lane slide.
    _playerX += (_targetX - _playerX) * min(1.0, clampedDt * 18);

    // Difficulty ramp.
    _scrollSpeed = min(760, _scrollSpeed + clampedDt * 11);

    if (_invincibleTimer > 0) {
      _invincibleTimer = max(0, _invincibleTimer - clampedDt);
    }

    // Distance score.
    _distanceAccumulator += _scrollSpeed * clampedDt;
    if (_distanceAccumulator >= 70) {
      final gained = _distanceAccumulator ~/ 70;
      score += gained;
      _distanceAccumulator -= gained * 70;
      onStateChanged();
    }

    // Spawn waves.
    _spawnTimer -= clampedDt;
    if (_spawnTimer <= 0) {
      _spawnWave();
      final baseInterval = (390 / _scrollSpeed).clamp(0.46, 1.05);
      _spawnTimer = baseInterval;
    }

    // Update obstacles and check collisions.
    for (int i = _obstacles.length - 1; i >= 0; i--) {
      final o = _obstacles[i];
      o.y += _scrollSpeed * clampedDt;
      if (o.y > size.y + 80) {
        _obstacles.removeAt(i);
        continue;
      }

      if (_invincibleTimer <= 0 && _hitsPlayer(o)) {
        _triggerGameOver();
        return;
      }
    }

    // Update coins and check pickups.
    for (int i = _coins.length - 1; i >= 0; i--) {
      final c = _coins[i];
      c.y += _scrollSpeed * clampedDt;
      if (c.y > size.y + 60) {
        _coins.removeAt(i);
        continue;
      }

      final dx = c.x - _playerX;
      final dy = c.y - _playerY;
      final pickDist = _playerRadius + c.radius + 8;
      if (dx * dx + dy * dy <= pickDist * pickDist) {
        coinsThisRun += 1;
        FeedbackService.instance.playCoin();
        score += 3;
        _spawnBurst(c.x, c.y, const Color(0xFFFFD54F), count: 10);
        _coins.removeAt(i);
        onStateChanged();
      }
    }
  }

  void _spawnWave() {
    final blockedCount = _scrollSpeed > 520 && _rng.nextDouble() < 0.45 ? 2 : 1;
    final lanes = [0, 1, 2]..shuffle(_rng);
    final blockedLanes = lanes.take(blockedCount).toSet();

    for (final lane in blockedLanes) {
      final width = _laneWidth * 0.68;
      _obstacles.add(
        _Obstacle(
          x: _laneCenterX(lane) - width / 2,
          y: -70,
          width: width,
          height: 36 + _rng.nextDouble() * 14,
          color: _rng.nextBool()
              ? const Color(0xFFFF2A85)
              : const Color(0xFFFF6D00),
        ),
      );
    }

    // Place a coin in one open lane most waves.
    final openLanes = lanes.where((l) => !blockedLanes.contains(l)).toList();
    if (openLanes.isNotEmpty && _rng.nextDouble() < 0.72) {
      final coinLane = openLanes[_rng.nextInt(openLanes.length)];
      _coins.add(
        _Coin(
          x: _laneCenterX(coinLane),
          y: -60,
          radius: min(14, _laneWidth * 0.12),
        ),
      );
    }
  }

  bool _hitsPlayer(_Obstacle o) {
    final closestX = _playerX.clamp(o.x, o.x + o.width);
    final closestY = _playerY.clamp(o.y, o.y + o.height);
    final dx = _playerX - closestX;
    final dy = _playerY - closestY;
    // Slightly forgiving hitbox feels fairer on mobile.
    final hitRadius = _playerRadius * 0.82;
    return dx * dx + dy * dy <= hitRadius * hitRadius;
  }

  void _triggerGameOver() {
    FeedbackService.instance.playCrash();
    status = GameStatus.gameOver;
    _spawnBurst(_playerX, _playerY, const Color(0xFFFF2A85), count: 28);
    _spawnBurst(_playerX, _playerY, _skinColor, count: 16);
    onStateChanged();
    onGameOver(score, coinsThisRun, !reviveUsedThisRun);
  }

  void _spawnBurst(double x, double y, Color color, {int count = 12}) {
    for (int i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * pi * 2;
      final speed = 90 + _rng.nextDouble() * 240;
      _particles.add(
        _Particle(
          x: x,
          y: y,
          vx: cos(angle) * speed,
          vy: sin(angle) * speed - 60,
          radius: 2.5 + _rng.nextDouble() * 4,
          color: color,
          life: 0.35 + _rng.nextDouble() * 0.35,
          maxLife: 0.7,
        ),
      );
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);

    // Background gradient.
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF0A0E21),
          Color(0xFF141838),
          Color(0xFF0A0E21),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    // Scrolling horizontal grid lines.
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1;
    for (double y = _gridOffset; y < size.y; y += 64) {
      canvas.drawLine(Offset(0, y), Offset(size.x, y), gridPaint);
    }

    // Lane dividers.
    final lanePaint = Paint()
      ..color = const Color(0xFF00E5FF).withValues(alpha: 0.16)
      ..strokeWidth = 2;
    for (int i = 1; i < laneCount; i++) {
      final x = _laneWidth * i;
      canvas.drawLine(Offset(x, 0), Offset(x, size.y), lanePaint);
    }

    // Obstacles.
    for (final o in _obstacles) {
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(o.x, o.y, o.width, o.height),
        const Radius.circular(10),
      );
      final glow = Paint()
        ..color = o.color.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
      canvas.drawRRect(rrect, glow);
      canvas.drawRRect(rrect, Paint()..color = o.color);
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    // Coins.
    for (final c in _coins) {
      final glow = Paint()
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawCircle(Offset(c.x, c.y), c.radius * 1.15, glow);
      canvas.drawCircle(
        Offset(c.x, c.y),
        c.radius,
        Paint()..color = const Color(0xFFFFC400),
      );
      canvas.drawCircle(
        Offset(c.x, c.y),
        c.radius * 0.52,
        Paint()..color = const Color(0xFFFFF8E1),
      );
    }

    // Player orb.
    final blinkHidden =
        _invincibleTimer > 0 && ((_invincibleTimer * 12).floor() % 2 == 0);
    if (status != GameStatus.gameOver && !blinkHidden) {
      final center = Offset(_playerX, _playerY);
      canvas.drawCircle(
        center,
        _playerRadius * 1.4,
        Paint()
          ..color = _skinColor.withValues(alpha: 0.38)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
      );
      if (_invincibleTimer > 0) {
        canvas.drawCircle(
          center,
          _playerRadius + 9,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
      }
      canvas.drawCircle(center, _playerRadius, Paint()..color = _skinColor);
      canvas.drawCircle(
        center + Offset(-_playerRadius * 0.25, -_playerRadius * 0.25),
        _playerRadius * 0.34,
        Paint()..color = Colors.white.withValues(alpha: 0.8),
      );
    }

    // Particles.
    for (final p in _particles) {
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(p.x, p.y),
        p.radius,
        Paint()..color = p.color.withValues(alpha: alpha),
      );
    }
  }
}

class _Obstacle {
  double x;
  double y;
  final double width;
  final double height;
  final Color color;

  _Obstacle({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.color,
  });
}

class _Coin {
  final double x;
  double y;
  final double radius;

  _Coin({required this.x, required this.y, required this.radius});
}

class _Particle {
  double x;
  double y;
  double vx;
  double vy;
  final double radius;
  final Color color;
  double life;
  final double maxLife;

  _Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.radius,
    required this.color,
    required this.life,
    required this.maxLife,
  });
}
