import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

enum PieceType {
  queen('♛'),
  rook('♜'),
  bishop('♝'),
  knight('♞'),
  king('♚');

  const PieceType(this.glyph);

  final String glyph;
}

enum CellState { empty, x, queen, rook, bishop, knight, king }

PieceType? pieceTypeOf(CellState state) {
  if (state.index < 2) return null;
  return PieceType.values[state.index - 2];
}

CellState cellStateOf(PieceType type) {
  return CellState.values[type.index + 2];
}

@immutable
class GameLevel {
  const GameLevel({
    required this.levelNumber,
    required this.gridSize,
    required this.colorRegions,
    required this.regionColors,
    required this.pieceTypeByRegion,
    required this.solution,
    required this.walls,
  });

  final int levelNumber;
  final int gridSize;
  final List<List<int>> colorRegions;
  final List<Color> regionColors;
  final List<PieceType> pieceTypeByRegion;
  final List<(int, int)> solution;
  final List<List<bool>> walls;

  int get regionCount => pieceTypeByRegion.length;

  bool isWall(int r, int c) => walls[r][c];
}

@immutable
class UserProgress {
  const UserProgress({
    this.currentLevel = 1,
    this.highestLevelCompleted = 0,
    this.bestMoves = const {},
    this.bestTimeSeconds = const {},
    this.savedLevelNumber,
    this.savedBoard,
    this.savedMoveCount = 0,
    this.savedElapsedSeconds = 0,
    this.lastDailyDate,
    this.dailyStreak = 0,
  });

  final int currentLevel;
  final int highestLevelCompleted;

  final Map<int, int> bestMoves;

  final Map<int, int> bestTimeSeconds;

  final int? savedLevelNumber;
  final List<List<int>>? savedBoard;
  final int savedMoveCount;
  final int savedElapsedSeconds;
  final String? lastDailyDate;
  final int dailyStreak;

  UserProgress copyWith({
    int? currentLevel,
    int? highestLevelCompleted,
    Map<int, int>? bestMoves,
    Map<int, int>? bestTimeSeconds,
    int? savedLevelNumber,
    List<List<int>>? savedBoard,
    int? savedMoveCount,
    int? savedElapsedSeconds,
    String? lastDailyDate,
    int? dailyStreak,
  }) {
    return UserProgress(
      currentLevel: currentLevel ?? this.currentLevel,
      highestLevelCompleted:
          highestLevelCompleted ?? this.highestLevelCompleted,
      bestMoves: bestMoves ?? this.bestMoves,
      bestTimeSeconds: bestTimeSeconds ?? this.bestTimeSeconds,
      savedLevelNumber: savedLevelNumber ?? this.savedLevelNumber,
      savedBoard: savedBoard ?? this.savedBoard,
      savedMoveCount: savedMoveCount ?? this.savedMoveCount,
      savedElapsedSeconds: savedElapsedSeconds ?? this.savedElapsedSeconds,
      lastDailyDate: lastDailyDate ?? this.lastDailyDate,
      dailyStreak: dailyStreak ?? this.dailyStreak,
    );
  }

  UserProgress incrementLevel() {
    return copyWith(
      currentLevel: currentLevel + 1,

      highestLevelCompleted: math.max(highestLevelCompleted, currentLevel),
    );
  }

  UserProgress recordLevelResult(int level, int moves, int seconds) {
    final newBestMoves = Map<int, int>.from(bestMoves);
    final newBestTime = Map<int, int>.from(bestTimeSeconds);

    final priorMoves = newBestMoves[level];
    if (priorMoves == null || moves < priorMoves) {
      newBestMoves[level] = moves;
    }
    final priorTime = newBestTime[level];
    if (priorTime == null || seconds < priorTime) {
      newBestTime[level] = seconds;
    }

    return copyWith(bestMoves: newBestMoves, bestTimeSeconds: newBestTime);
  }

  UserProgress withSavedGame({
    required int levelNumber,
    required List<List<CellState>> board,
    required int moveCount,
    required int elapsedSeconds,
  }) {
    return copyWith(
      savedLevelNumber: levelNumber,
      savedBoard: board
          .map((row) => row.map((cell) => cell.index).toList())
          .toList(),
      savedMoveCount: moveCount,
      savedElapsedSeconds: elapsedSeconds,
    );
  }

  static String dailyKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static int dailySeed(DateTime date) {
    return date.year * 10000 + date.month * 100 + date.day;
  }

  bool isDailyCompletedOn(DateTime date) => lastDailyDate == dailyKey(date);

  UserProgress recordDailyCompletion(DateTime date) {
    final today = dailyKey(date);
    if (lastDailyDate == today) return this;
    final yesterday = dailyKey(date.subtract(const Duration(days: 1)));
    final nextStreak = lastDailyDate == yesterday ? dailyStreak + 1 : 1;
    return copyWith(lastDailyDate: today, dailyStreak: nextStreak);
  }

  UserProgress withoutSavedGame() {
    return UserProgress(
      currentLevel: currentLevel,
      highestLevelCompleted: highestLevelCompleted,
      bestMoves: bestMoves,
      bestTimeSeconds: bestTimeSeconds,
      savedLevelNumber: null,
      savedBoard: null,
      savedMoveCount: 0,
      savedElapsedSeconds: 0,
      lastDailyDate: lastDailyDate,
      dailyStreak: dailyStreak,
    );
  }
}

@immutable
class AppSettings {
  const AppSettings({
    this.isColorblindMode = false,
    this.isAutoCrossDisabled = false,
  });

  final bool isColorblindMode;
  final bool isAutoCrossDisabled;

  AppSettings copyWith({bool? isColorblindMode, bool? isAutoCrossDisabled}) {
    return AppSettings(
      isColorblindMode: isColorblindMode ?? this.isColorblindMode,
      isAutoCrossDisabled: isAutoCrossDisabled ?? this.isAutoCrossDisabled,
    );
  }
}
