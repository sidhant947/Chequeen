import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chequeen/core/models.dart';

class ProgressService {
  static const String _key = 'chequeen_user_progress_v2';

  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  Future<UserProgress> getProgress() async {
    final raw = _prefs.getString(_key);
    if (raw == null) return const UserProgress();
    return _decode(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveProgress(UserProgress progress) async {
    await _prefs.setString(_key, jsonEncode(_encode(progress)));
  }

  Future<void> clearProgress() async {
    await _prefs.remove(_key);
  }

  Map<String, dynamic> _encode(UserProgress p) => {
    'currentLevel': p.currentLevel,
    'highestLevelCompleted': p.highestLevelCompleted,
    'bestMoves': p.bestMoves.map((k, v) => MapEntry('$k', v)),
    'bestTimeSeconds': p.bestTimeSeconds.map((k, v) => MapEntry('$k', v)),
    'savedLevelNumber': p.savedLevelNumber,
    'savedBoard': p.savedBoard,
    'savedMoveCount': p.savedMoveCount,
    'savedElapsedSeconds': p.savedElapsedSeconds,
    'lastDailyDate': p.lastDailyDate,
    'dailyStreak': p.dailyStreak,
  };

  UserProgress _decode(Map<String, dynamic> json) => UserProgress(
    currentLevel: json['currentLevel'] as int? ?? 1,
    highestLevelCompleted: json['highestLevelCompleted'] as int? ?? 0,
    bestMoves: _intMap(json['bestMoves']),
    bestTimeSeconds: _intMap(json['bestTimeSeconds']),
    savedLevelNumber: json['savedLevelNumber'] as int?,
    savedBoard: _board(json['savedBoard']),
    savedMoveCount: json['savedMoveCount'] as int? ?? 0,
    savedElapsedSeconds: json['savedElapsedSeconds'] as int? ?? 0,
    lastDailyDate: json['lastDailyDate'] as String?,
    dailyStreak: json['dailyStreak'] as int? ?? 0,
  );

  Map<int, int> _intMap(Object? raw) {
    final map = raw as Map<String, dynamic>? ?? const {};
    return map.map((key, value) => MapEntry(int.parse(key), value as int));
  }

  List<List<int>>? _board(Object? raw) {
    final rows = raw as List<dynamic>?;
    return rows
        ?.map((row) => (row as List<dynamic>).cast<int>())
        .toList(growable: false);
  }
}

class SettingsService {
  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  AppSettings getSettings() {
    return AppSettings(
      isColorblindMode: _prefs.getBool('colorblind_mode') ?? false,
      isAutoCrossDisabled: _prefs.getBool('auto_cross_disabled') ?? false,
    );
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _prefs.setBool('colorblind_mode', settings.isColorblindMode);
    await _prefs.setBool('auto_cross_disabled', settings.isAutoCrossDisabled);
  }
}

class ProgressRepository extends ChangeNotifier {
  ProgressRepository({required this.progressService});

  final ProgressService progressService;
  UserProgress? _cachedProgress;

  Future<UserProgress> getProgress() async {
    if (_cachedProgress != null) return _cachedProgress!;
    _cachedProgress = await progressService.getProgress();
    return _cachedProgress!;
  }

  Future<void> saveProgress(UserProgress progress) async {
    _cachedProgress = progress;
    await progressService.saveProgress(progress);
    notifyListeners();
  }

  Future<void> completeLevel(int levelNumber) async {
    final current = await getProgress();
    if (levelNumber != current.highestLevelCompleted + 1) return;
    await saveProgress(current.incrementLevel());
  }

  Future<void> completeDaily(DateTime date) async {
    final current = await getProgress();
    await saveProgress(current.recordDailyCompletion(date));
  }

  Future<void> recordLevelResult(int level, int moves, int seconds) async {
    final current = await getProgress();
    await saveProgress(current.recordLevelResult(level, moves, seconds));
  }

  Future<void> saveInProgress(
    int level,
    List<List<CellState>> board,
    int moves,
    int seconds,
  ) async {
    final current = await getProgress();
    await saveProgress(
      current.withSavedGame(
        levelNumber: level,
        board: board,
        moveCount: moves,
        elapsedSeconds: seconds,
      ),
    );
  }

  Future<void> clearInProgress() async {
    final current = await getProgress();
    if (current.savedLevelNumber == null) return;
    await saveProgress(current.withoutSavedGame());
  }

  Future<void> resetProgress() async {
    _cachedProgress = null;
    await progressService.clearProgress();
    notifyListeners();
  }
}
