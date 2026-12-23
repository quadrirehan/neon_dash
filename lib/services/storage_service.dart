import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PlayerSkin {
  final String id;
  final String name;
  final Color color;
  final int cost;

  const PlayerSkin({
    required this.id,
    required this.name,
    required this.color,
    required this.cost,
  });

  static const List<PlayerSkin> catalog = [
    PlayerSkin(
      id: 'cyan',
      name: 'Pulse Cyan',
      color: Color(0xFF00E5FF),
      cost: 0,
    ),
    PlayerSkin(
      id: 'magenta',
      name: 'Nova Pink',
      color: Color(0xFFFF2A85),
      cost: 50,
    ),
    PlayerSkin(
      id: 'lime',
      name: 'Volt Lime',
      color: Color(0xFF7CFF00),
      cost: 120,
    ),
    PlayerSkin(
      id: 'gold',
      name: 'Solar Gold',
      color: Color(0xFFFFC400),
      cost: 250,
    ),
  ];

  static PlayerSkin byId(String id) {
    return catalog.firstWhere(
      (s) => s.id == id,
      orElse: () => catalog.first,
    );
  }
}

class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  static const _kHighScore = 'high_score';
  static const _kCoins = 'coins';
  static const _kSelectedSkin = 'selected_skin';
  static const _kUnlockedSkins = 'unlocked_skins';

  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  int get highScore => _prefs.getInt(_kHighScore) ?? 0;

  Future<bool> saveScore(int score) async {
    if (score > highScore) {
      await _prefs.setInt(_kHighScore, score);
      return true;
    }
    return false;
  }

  int get coins => _prefs.getInt(_kCoins) ?? 0;

  Future<void> addCoins(int amount) async {
    await _prefs.setInt(_kCoins, coins + amount);
  }

  Future<bool> spendCoins(int amount) async {
    if (coins < amount) return false;
    await _prefs.setInt(_kCoins, coins - amount);
    return true;
  }

  String get selectedSkinId => _prefs.getString(_kSelectedSkin) ?? 'cyan';

  PlayerSkin get selectedSkin => PlayerSkin.byId(selectedSkinId);

  Future<void> selectSkin(String id) async {
    await _prefs.setString(_kSelectedSkin, id);
  }

  List<String> get unlockedSkinIds =>
      _prefs.getStringList(_kUnlockedSkins) ?? ['cyan'];

  bool isSkinUnlocked(String id) => unlockedSkinIds.contains(id);

  Future<void> unlockSkin(String id) async {
    final current = unlockedSkinIds.toList();
    if (!current.contains(id)) {
      current.add(id);
      await _prefs.setStringList(_kUnlockedSkins, current);
    }
  }
}
