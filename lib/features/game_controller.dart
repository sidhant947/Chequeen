import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:chequeen/core/storage.dart';
import 'package:chequeen/core/models.dart';
import 'package:chequeen/core/engine.dart';
import 'package:chequeen/core/providers.dart';

@immutable
class GameViewModelState {
  const GameViewModelState({
    this.level,
    this.board = const [],
    this.conflicts = const [],
    this.isLoading = false,
    this.isComplete = false,
    this.moveCount = 0,
    this.elapsedSeconds = 0,
    this.error,
    this.isRandomMode = false,
    this.isDaily = false,
    this.isNewBest = false,
    this.randomDifficulty,
    this.randomSeed,
    this.randomGridSize,
  });

  final GameLevel? level;
  final List<List<CellState>> board;
  final List<List<bool>> conflicts;
  final bool isLoading;
  final bool isComplete;
  final int moveCount;
  final int elapsedSeconds;
  final String? error;
  final bool isRandomMode;
  final bool isDaily;
  final bool isNewBest;
  final String? randomDifficulty;
  final int? randomSeed;
  final int? randomGridSize;

  GameViewModelState copyWith({
    GameLevel? level,
    List<List<CellState>>? board,
    List<List<bool>>? conflicts,
    bool? isLoading,
    bool? isComplete,
    int? moveCount,
    int? elapsedSeconds,
    String? error,
    bool? isRandomMode,
    bool? isDaily,
    bool? isNewBest,
    String? randomDifficulty,
    int? randomSeed,
    int? randomGridSize,
  }) {
    return GameViewModelState(
      level: level ?? this.level,
      board: board ?? this.board,
      conflicts: conflicts ?? this.conflicts,
      isLoading: isLoading ?? this.isLoading,
      isComplete: isComplete ?? this.isComplete,
      moveCount: moveCount ?? this.moveCount,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      error: error,
      isRandomMode: isRandomMode ?? this.isRandomMode,
      isDaily: isDaily ?? this.isDaily,
      isNewBest: isNewBest ?? this.isNewBest,
      randomDifficulty: randomDifficulty ?? this.randomDifficulty,
      randomSeed: randomSeed ?? this.randomSeed,
      randomGridSize: randomGridSize ?? this.randomGridSize,
    );
  }
}

class GameViewModel extends StateNotifier<GameViewModelState> {
  GameViewModel({
    required this.progressRepository,
    required this.levelGenerator,
  }) : super(const GameViewModelState());

  final ProgressRepository progressRepository;
  final LevelGenerator levelGenerator;

  Timer? _timer;

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        _stopTimer();
        return;
      }
      if (state.isComplete) {
        _timer?.cancel();
        return;
      }
      state = state.copyWith(elapsedSeconds: state.elapsedSeconds + 1);
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  List<List<CellState>> _emptyBoard(int n) =>
      List.generate(n, (_) => List<CellState>.filled(n, CellState.empty));

  Future<void> loadLevel(int levelNumber) async {
    state = const GameViewModelState(isLoading: true);

    try {
      final level = await levelGenerator.generateAsync(levelNumber);
      if (!mounted) return;

      final progress = await progressRepository.getProgress();
      if (!mounted) return;

      List<List<CellState>> board;
      int moveCount = 0;
      int elapsed = 0;
      if (progress.savedLevelNumber == levelNumber &&
          progress.savedBoard != null &&
          progress.savedBoard!.length == level.gridSize) {
        board = progress.savedBoard!
            .map(
              (row) =>
                  row.map((i) => CellState.values[i]).toList(growable: false),
            )
            .toList();
        moveCount = progress.savedMoveCount;
        elapsed = progress.savedElapsedSeconds;
      } else {
        board = _emptyBoard(level.gridSize);
      }

      final conflicts = CellRules.computeConflicts(board, level);
      final isComplete = CellRules.isComplete(board, level);

      state = GameViewModelState(
        level: level,
        board: board,
        conflicts: conflicts,
        moveCount: moveCount,
        elapsedSeconds: elapsed,
        isComplete: isComplete,
      );
      if (!isComplete) _startTimer();
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load level: $e',
      );
    }
  }

  int _parseGridSize(String difficulty) {
    final lower = difficulty.toLowerCase().trim();
    final parsed = int.tryParse(lower.split('x').first.trim());
    if (parsed != null && parsed >= 4 && parsed <= 8) return parsed;
    return 5;
  }

  Future<void> loadRandomLevel(
    String difficulty, {
    int? seed,
    bool isDaily = false,
  }) async {
    final int levelSeed = seed ?? DateTime.now().millisecondsSinceEpoch;
    final int gridSize = _parseGridSize(difficulty);

    state = GameViewModelState(
      isLoading: true,
      isRandomMode: true,
      isDaily: isDaily,
      randomDifficulty: difficulty,
      randomSeed: levelSeed,
      randomGridSize: gridSize,
    );

    try {
      final level = await levelGenerator.generateRandomAsync(
        gridSize: gridSize,
        seed: levelSeed,
      );
      if (!mounted) return;

      final board = _emptyBoard(gridSize);
      final conflicts = CellRules.computeConflicts(board, level);

      state = state.copyWith(
        level: level,
        board: board,
        conflicts: conflicts,
        moveCount: 0,
        elapsedSeconds: 0,
        isLoading: false,
        randomGridSize: gridSize,
      );
      _startTimer();
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load random level: $e',
      );
    }
  }

  void placePiece(int r, int c) {
    final level = state.level;
    if (state.isComplete || level == null) return;
    if (level.isWall(r, c)) return;
    final region = level.colorRegions[r][c];
    if (region < 0) return;

    final current = state.board[r][c];
    final existingPiece = pieceTypeOf(current);
    final next = existingPiece != null
        ? CellState.empty
        : cellStateOf(level.pieceTypeByRegion[region]);
    if (current == next) return;

    final newBoard = List.generate(
      level.gridSize,
      (row) => List<CellState>.from(state.board[row]),
    );
    if (existingPiece == null) {
      for (int row = 0; row < level.gridSize; row++) {
        for (int col = 0; col < level.gridSize; col++) {
          if (level.colorRegions[row][col] == region &&
              pieceTypeOf(newBoard[row][col]) != null) {
            newBoard[row][col] = CellState.empty;
          }
        }
      }
    }
    newBoard[r][c] = next;

    _applyBoard(newBoard, movesDelta: 1, impact: HapticFeedback.mediumImpact);
  }

  void toggleMark(int r, int c) {
    final level = state.level;
    if (state.isComplete || level == null) return;
    if (level.isWall(r, c)) return;

    final current = state.board[r][c];
    if (pieceTypeOf(current) != null) return;
    final next = current == CellState.x ? CellState.empty : CellState.x;
    setMark(r, c, next);
  }

  void setMark(int r, int c, CellState next) {
    final level = state.level;
    if (state.isComplete || level == null) return;
    if (level.isWall(r, c)) return;
    if (next != CellState.x && next != CellState.empty) return;

    final current = state.board[r][c];
    if (pieceTypeOf(current) != null || current == next) return;

    final newBoard = List.generate(
      level.gridSize,
      (row) => List<CellState>.from(state.board[row]),
    );
    newBoard[r][c] = next;

    _applyBoard(newBoard, movesDelta: 1, impact: HapticFeedback.lightImpact);
  }

  void _applyBoard(
    List<List<CellState>> newBoard, {
    required int movesDelta,
    required VoidCallback impact,
  }) {
    final level = state.level!;
    final newConflicts = CellRules.computeConflicts(newBoard, level);
    final isComplete = CellRules.isComplete(newBoard, level);

    if (isComplete) {
      HapticFeedback.heavyImpact();
      _stopTimer();
    } else {
      impact();
    }

    state = state.copyWith(
      board: newBoard,
      conflicts: newConflicts,
      moveCount: state.moveCount + movesDelta,
      isComplete: isComplete,
    );

    _persistInProgress();
  }

  void _persistInProgress() {
    final level = state.level;
    if (level == null || state.isRandomMode) return;
    if (state.isComplete) return;
    progressRepository.saveInProgress(
      level.levelNumber,
      state.board,
      state.moveCount,
      state.elapsedSeconds,
    );
  }

  Future<void> completeLevel() async {
    final level = state.level;
    if (level == null || !state.isComplete) return;
    if (state.isDaily) {
      await progressRepository.completeDaily(DateTime.now());
    } else if (!state.isRandomMode) {
      final before = await progressRepository.getProgress();
      if (!mounted) return;
      final priorBestMoves = before.bestMoves[level.levelNumber];
      final priorBestTime = before.bestTimeSeconds[level.levelNumber];
      final isNewBest =
          (priorBestMoves != null && state.moveCount < priorBestMoves) ||
          (priorBestTime != null && state.elapsedSeconds < priorBestTime);
      if (isNewBest) {
        state = state.copyWith(isNewBest: true);
      }

      await progressRepository.completeLevel(level.levelNumber);
      if (!mounted) return;
      await progressRepository.recordLevelResult(
        level.levelNumber,
        state.moveCount,
        state.elapsedSeconds,
      );
      if (!mounted) return;
      await progressRepository.clearInProgress();
    }
  }

  Future<void> resetLevel() async {
    final level = state.level;
    if (level == null) return;
    if (state.isRandomMode) {
      await loadRandomLevel(
        state.randomDifficulty ?? '5x5',
        seed: state.randomSeed,
        isDaily: state.isDaily,
      );
    } else {
      await progressRepository.clearInProgress();
      if (!mounted) return;
      await loadLevel(level.levelNumber);
    }
  }

  @override
  void dispose() {
    _stopTimer();
    super.dispose();
  }
}

final gameViewModelProvider =
    StateNotifierProvider.autoDispose<GameViewModel, GameViewModelState>((ref) {
      final progressRepository = ref.read(progressRepositoryProvider);
      final levelGenerator = ref.read(levelGeneratorProvider);
      return GameViewModel(
        progressRepository: progressRepository,
        levelGenerator: levelGenerator,
      );
    });
