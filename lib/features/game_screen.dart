import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import 'package:chequeen/core/models.dart';
import 'package:chequeen/core/engine.dart';
import 'package:chequeen/core/theme.dart';
import 'package:chequeen/core/widgets.dart';
import 'package:chequeen/features/game_controller.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:chequeen/features/settings_controller.dart';

class GameView extends ConsumerStatefulWidget {
  const GameView({
    super.key,
    required this.levelNumber,
    this.isRandom = false,
    this.isDaily = false,
    this.randomSeed,
    this.randomDifficulty = '5x5',
  });

  final int levelNumber;
  final bool isRandom;
  final bool isDaily;
  final int? randomSeed;
  final String randomDifficulty;

  @override
  ConsumerState<GameView> createState() => _GameViewState();
}

class _GameViewState extends ConsumerState<GameView>
    with TickerProviderStateMixin {
  late final AnimationController _shakeController;
  late final AnimationController _regionFlashController;
  int? _flashRegion;
  CellState? _dragTarget;
  (int, int)? _lastDragCell;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _regionFlashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    Future.microtask(() {
      if (!mounted) return;
      if (widget.isRandom) {
        ref
            .read(gameViewModelProvider.notifier)
            .loadRandomLevel(
              widget.randomDifficulty,
              seed: widget.randomSeed,
              isDaily: widget.isDaily,
            );
      } else {
        ref.read(gameViewModelProvider.notifier).loadLevel(widget.levelNumber);
      }
    });
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _regionFlashController.dispose();
    super.dispose();
  }

  int _countConflicts(List<List<bool>>? grid) {
    if (grid == null) return 0;
    var count = 0;
    for (final row in grid) {
      for (final cell in row) {
        if (cell) count++;
      }
    }
    return count;
  }

  void _flashPlacedRegion(GameViewModelState? prev, GameViewModelState next) {
    final level = next.level;
    final before = prev?.level;
    if (level == null || before == null || before != level) return;
    for (var r = 0; r < level.gridSize; r++) {
      for (var c = 0; c < level.gridSize; c++) {
        final wasEmpty = pieceTypeOf(prev!.board[r][c]) == null;
        final nowPiece = pieceTypeOf(next.board[r][c]) != null;
        if (wasEmpty && nowPiece) {
          _flashRegion = level.colorRegions[r][c];
          _regionFlashController.forward(from: 0.0);
          return;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(
      gameViewModelProvider.select(
        (s) => (
          s.isLoading,
          s.error,
          s.isComplete,
          s.level,
          s.board,
          s.conflicts,
          s.moveCount,
          s.isRandomMode,
          s.isDaily,
          s.isNewBest,
          s.randomDifficulty,
          s.randomGridSize,
        ),
      ),
    );
    final state = ref.read(gameViewModelProvider);
    ref.listen<GameViewModelState>(gameViewModelProvider, (prev, next) {
      if (next.isComplete && !(prev?.isComplete ?? false)) {
        ref.read(gameViewModelProvider.notifier).completeLevel();
      }
      if (_countConflicts(next.conflicts) > _countConflicts(prev?.conflicts)) {
        _shakeController.forward(from: 0.0);
      }
      _flashPlacedRegion(prev, next);
    });

    return PopScope(
      canPop:
          state.isComplete ||
          state.isLoading ||
          state.error != null ||
          !state.isRandomMode ||
          state.moveCount == 0,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await _confirmLeave(context);
        if (leave && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: Stack(
          children: [
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _circleButton(
                          icon: Icons.arrow_back_ios_new_rounded,
                          iconSize: 18,
                          onTap: () => Navigator.maybePop(context),
                        ),
                        Text(
                          state.isDaily
                              ? 'Daily Challenge'
                              : state.isRandomMode
                              ? _difficultyLabel(state.randomDifficulty)
                              : 'Level ${widget.levelNumber}',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(color: AppColors.headingDark),
                        ),
                        _circleButton(
                          icon: Icons.refresh_rounded,
                          iconSize: 20,
                          onTap: () => ref
                              .read(gameViewModelProvider.notifier)
                              .resetLevel(),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: state.isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : state.error != null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  state.error!,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(color: Colors.red),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton(
                                  onPressed: () => ref
                                      .read(gameViewModelProvider.notifier)
                                      .resetLevel(),
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          )
                        : _buildGame(state),
                  ),
                ],
              ),
            ),
            ConfettiOverlay(
              active: state.isComplete,
              colors: state.level?.regionColors ?? const [],
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirmLeave(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.75),
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border, width: 1.5),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Leave Game?',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: AppColors.headingDark),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: TangibleButton(
                      text: 'Cancel',
                      isSecondary: true,
                      height: 46,
                      onPressed: () => Navigator.pop(dialogContext, false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TangibleButton(
                      text: 'Leave',
                      backgroundColor: const Color(0xFFD32F2F),
                      textColor: Colors.white,
                      borderColor: const Color(0xFFFF5252),
                      height: 46,
                      onPressed: () => Navigator.pop(dialogContext, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return result ?? false;
  }

  Widget _buildGame(GameViewModelState state) {
    final level = state.level;
    if (level == null) return const SizedBox.shrink();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _stat('Moves', '${state.moveCount}', Icons.trending_up_rounded),
              _verticalDivider(),
              Consumer(
                builder: (context, ref, _) {
                  final elapsedSeconds = ref.watch(
                    gameViewModelProvider.select((s) => s.elapsedSeconds),
                  );
                  return _stat(
                    'Time',
                    _formatTime(elapsedSeconds),
                    Icons.timer_outlined,
                  );
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: RepaintBoundary(
                child: AspectRatio(
                  aspectRatio: 1.0,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final n = level.gridSize;
                      final cellSize = constraints.maxWidth / n;
                      final settings = ref.watch(settingsProvider);
                      final blockedGrid = !settings.isAutoCrossDisabled
                          ? CellRules.computeBlockedGrid(state.board, level)
                          : null;
                      final isColorblindMode = settings.isColorblindMode;

                      return AnimatedBuilder(
                        animation: _shakeController,
                        builder: (context, child) {
                          final t = _shakeController.value;
                          final dx = t == 0 || t == 1
                              ? 0.0
                              : math.sin(t * math.pi * 4) * 5.0 * (1.0 - t);
                          return Transform.translate(
                            offset: Offset(dx, 0),
                            child: child,
                          );
                        },
                        child: GestureDetector(
                          onPanStart: (details) {
                            final r = (details.localPosition.dy ~/ cellSize)
                                .clamp(0, n - 1);
                            final c = (details.localPosition.dx ~/ cellSize)
                                .clamp(0, n - 1);
                            final current = state.board[r][c];
                            if (pieceTypeOf(current) != null) {
                              _dragTarget = null;
                              return;
                            }
                            _dragTarget = current == CellState.x
                                ? CellState.empty
                                : CellState.x;
                            _lastDragCell = (r, c);
                            ref
                                .read(gameViewModelProvider.notifier)
                                .setMark(r, c, _dragTarget!);
                          },
                          onPanUpdate: (details) {
                            final target = _dragTarget;
                            if (target == null) return;
                            final r = (details.localPosition.dy ~/ cellSize)
                                .clamp(0, n - 1);
                            final c = (details.localPosition.dx ~/ cellSize)
                                .clamp(0, n - 1);
                            if (_lastDragCell == (r, c)) return;
                            _lastDragCell = (r, c);
                            ref
                                .read(gameViewModelProvider.notifier)
                                .setMark(r, c, target);
                          },
                          onPanEnd: (_) {
                            _dragTarget = null;
                            _lastDragCell = null;
                          },
                          onPanCancel: () {
                            _dragTarget = null;
                            _lastDragCell = null;
                          },
                          child: AnimatedBuilder(
                            animation: _regionFlashController,
                            builder: (context, _) {
                              final flash = Curves.easeOut.transform(
                                1 - _regionFlashController.value,
                              );
                              return Column(
                                children: List.generate(n, (r) {
                                  return Expanded(
                                    child: Row(
                                      children: List.generate(n, (c) {
                                        final cellState = state.board[r][c];
                                        final hasConflict =
                                            state.conflicts[r][c];
                                        final regionIndex =
                                            level.colorRegions[r][c];
                                        final isWall = level.isWall(r, c);
                                        final regionColor = regionIndex >= 0
                                            ? level.regionColors[regionIndex]
                                            : AppColors.surface;
                                        final blocked =
                                            blockedGrid != null &&
                                            blockedGrid[r][c];

                                        Border? regionBorder;
                                        if (isColorblindMode &&
                                            regionIndex >= 0) {
                                          final topDiff =
                                              r == 0 ||
                                              level.colorRegions[r - 1][c] !=
                                                  regionIndex;
                                          final bottomDiff =
                                              r == n - 1 ||
                                              level.colorRegions[r + 1][c] !=
                                                  regionIndex;
                                          final leftDiff =
                                              c == 0 ||
                                              level.colorRegions[r][c - 1] !=
                                                  regionIndex;
                                          final rightDiff =
                                              c == n - 1 ||
                                              level.colorRegions[r][c + 1] !=
                                                  regionIndex;
                                          const borderSide = BorderSide(
                                            color: Colors.black,
                                            width: 3.0,
                                          );
                                          regionBorder = Border(
                                            top: topDiff
                                                ? borderSide
                                                : BorderSide.none,
                                            bottom: bottomDiff
                                                ? borderSide
                                                : BorderSide.none,
                                            left: leftDiff
                                                ? borderSide
                                                : BorderSide.none,
                                            right: rightDiff
                                                ? borderSide
                                                : BorderSide.none,
                                          );
                                        }

                                        return Expanded(
                                          child: ChequeenCell(
                                            key: ValueKey(
                                              '${identityHashCode(level)}-$r-$c',
                                            ),
                                            cellSize: cellSize,
                                            cellState: cellState,
                                            hasConflict: hasConflict,
                                            isAutoBlocked: blocked,
                                            regionColor: regionColor,
                                            regionBorder: regionBorder,
                                            regionPiece: regionIndex >= 0
                                                ? level
                                                      .pieceTypeByRegion[regionIndex]
                                                : null,
                                            isWall: isWall,
                                            entranceDelayMs: (r * n + c) * 5,
                                            regionFlash:
                                                _flashRegion == regionIndex
                                                ? flash
                                                : 0.0,
                                            celebrate: state.isComplete,
                                            celebrateDelayMs: (r + c) * 40,
                                            onTap: () => ref
                                                .read(
                                                  gameViewModelProvider
                                                      .notifier,
                                                )
                                                .placePiece(r, c),
                                            onLongPress: () => ref
                                                .read(
                                                  gameViewModelProvider
                                                      .notifier,
                                                )
                                                .toggleMark(r, c),
                                          ),
                                        );
                                      }),
                                    ),
                                  );
                                }),
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        if (state.isComplete)
          _buildCompletedBottom(state)
        else ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Tap: place  •  Hold or drag: mark X',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.subtext),
            ),
          ),
        ],
      ],
    );
  }

  Widget _circleButton({
    required IconData icon,
    required VoidCallback onTap,
    double iconSize = 20,
    bool enabled = true,
  }) {
    return GestureDetector(
      onTap: enabled
          ? () {
              HapticFeedback.lightImpact();
              onTap();
            }
          : null,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: enabled ? 1.0 : 0.35),
          shape: BoxShape.circle,
          border: Border.all(
            color: AppColors.border.withValues(alpha: enabled ? 1.0 : 0.35),
            width: 1.0,
          ),
        ),
        child: Icon(
          icon,
          size: iconSize,
          color: AppColors.headingDark.withValues(alpha: enabled ? 1.0 : 0.35),
        ),
      ),
    );
  }

  String _difficultyLabel(String? difficulty) {
    switch (difficulty) {
      case '4x4':
        return 'Easy';
      case '6x6':
        return 'Medium';
      case '8x8':
        return 'Hard';
    }
    final grid = difficulty?.split('x').first;
    return grid != null ? '$grid x $grid' : 'Puzzle';
  }

  String _formatTime(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Widget _stat(String label, String value, IconData icon) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.headingDark),
        const SizedBox(height: 4),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 1.35, end: 1.0).animate(animation),
              child: child,
            ),
          ),
          child: Text(
            value,
            key: ValueKey(value),
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: AppColors.headingDark),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.subtext),
        ),
      ],
    );
  }

  Widget _verticalDivider() {
    return Container(width: 1, height: 26, color: AppColors.gridLines);
  }

  Widget _buildCompletedBottom(GameViewModelState state) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 28 * (1 - t)),
          child: child,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  state.isDaily ? 'Daily Complete!' : 'Level Complete!',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: AppColors.headingDark),
                ),
                if (state.isNewBest) ...[
                  const SizedBox(width: 8),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutBack,
                    builder: (context, t, child) =>
                        Transform.scale(scale: t, child: child),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFCC00),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'New Best',
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: const Color(0xFF121212)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            TangibleButton(
              text: state.isDaily
                  ? 'Back Home'
                  : state.isRandomMode
                  ? 'Play Again'
                  : 'Next Level',
              height: 38,
              backgroundColor: AppColors.primary,
              textColor: AppColors.headingDark,
              borderColor: AppColors.border,
              onPressed: () {
                final notifier = ref.read(gameViewModelProvider.notifier);
                if (state.isDaily) {
                  Navigator.pop(context);
                } else if (state.isRandomMode) {
                  notifier.loadRandomLevel(state.randomDifficulty ?? '5x5');
                } else {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          GameView(levelNumber: widget.levelNumber + 1),
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: 8),
            TangibleButton(
              text: 'Buy Me a Coffee',
              isSecondary: true,
              height: 38,
              backgroundColor: AppColors.surface,
              textColor: AppColors.headingDark,
              borderColor: AppColors.border,
              onPressed: _openKoFiUrl,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openKoFiUrl() async {
    final uri = Uri.parse('https://ko-fi.com/sidhant947');
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      try {
        await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
      } catch (_) {}
    }
  }
}

class ChequeenCell extends StatefulWidget {
  const ChequeenCell({
    super.key,
    required this.cellSize,
    required this.cellState,
    required this.hasConflict,
    required this.isAutoBlocked,
    required this.regionColor,
    required this.regionPiece,
    required this.isWall,
    this.regionBorder,
    this.regionFlash = 0.0,
    this.entranceDelayMs = 0,
    this.celebrate = false,
    this.celebrateDelayMs = 0,
    required this.onTap,
    required this.onLongPress,
  });

  final double cellSize;
  final CellState cellState;
  final bool hasConflict;
  final bool isAutoBlocked;
  final Color regionColor;
  final PieceType? regionPiece;
  final bool isWall;
  final Border? regionBorder;
  final double regionFlash;
  final int entranceDelayMs;
  final bool celebrate;
  final int celebrateDelayMs;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  State<ChequeenCell> createState() => _ChequeenCellState();
}

class _ChequeenCellState extends State<ChequeenCell>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _conflictController;
  late final AnimationController _entranceController;
  late final AnimationController _celebrateController;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _celebrateAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _scaleAnimation = Tween<double>(
      begin: 0.3,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

    _conflictController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );

    _celebrateController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _celebrateAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 1.18,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.18,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 60,
      ),
    ]).animate(_celebrateController);

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    if (widget.entranceDelayMs > 0) {
      Future.delayed(Duration(milliseconds: widget.entranceDelayMs), () {
        if (mounted) _entranceController.forward();
      });
    } else {
      _entranceController.forward();
    }

    if (widget.cellState != CellState.empty) {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant ChequeenCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cellState != widget.cellState) {
      if (widget.cellState != CellState.empty) {
        _controller.forward(from: 0.0);
      } else {
        _controller.reverse(from: 1.0);
      }
    }
    if (widget.hasConflict && !oldWidget.hasConflict) {
      _conflictController.forward(from: 0.0);
    }
    if (widget.celebrate && !oldWidget.celebrate) {
      Future.delayed(Duration(milliseconds: widget.celebrateDelayMs), () {
        if (mounted) _celebrateController.forward(from: 0.0);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _conflictController.dispose();
    _entranceController.dispose();
    _celebrateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isWall) {
      return FadeTransition(
        opacity: _entranceController,
        child: Padding(
          padding: const EdgeInsets.all(1.5),
          child: SizedBox.expand(
            child: CustomPaint(painter: const _WallPainter()),
          ),
        ),
      );
    }

    return FadeTransition(
      opacity: _entranceController,
      child: GestureDetector(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: Container(
          margin: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(
            color: widget.regionColor,
            border: widget.regionBorder,
          ),
          alignment: Alignment.center,
          child: Stack(
            alignment: Alignment.center,
            children: [
              _buildContent(widget.cellSize),
              if (widget.regionFlash > 0)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      color: Colors.white.withValues(
                        alpha: 0.55 * widget.regionFlash,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(double cellSize) {
    final type = pieceTypeOf(widget.cellState);
    final fg = widget.regionColor.computeLuminance() > 0.45
        ? const Color(0xFF1A1A1A)
        : Colors.white;

    if (type != null) {
      return ScaleTransition(
        scale: _scaleAnimation,
        child: ScaleTransition(
          scale: _celebrateAnimation,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (widget.hasConflict)
                AnimatedBuilder(
                  animation: _conflictController,
                  builder: (context, child) => Transform.scale(
                    scale:
                        1.0 +
                        0.3 * math.sin(_conflictController.value * math.pi),
                    child: child,
                  ),
                  child: Container(
                    width: cellSize * 0.88,
                    height: cellSize * 0.88,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.45),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              SizedBox.square(
                dimension: cellSize * 0.52,
                child: FittedBox(
                  child: Text(
                    type.glyph,
                    style: TextStyle(
                      height: 1.0,
                      color: widget.hasConflict ? Colors.red : fg,
                      shadows: [
                        Shadow(
                          color: fg == Colors.white
                              ? const Color(0x66000000)
                              : const Color(0x33FFFFFF),
                          blurRadius: 2,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (widget.cellState == CellState.x) {
      return ScaleTransition(
        scale: _scaleAnimation,
        child: CrossWidget(
          size: (cellSize * 0.72).clamp(18.0, 56.0),
          color: fg,
        ),
      );
    }

    if (widget.isAutoBlocked) {
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 120),
        builder: (context, t, child) => Opacity(opacity: t, child: child),
        child: CrossWidget(
          size: (cellSize * 0.44).clamp(12.0, 34.0),
          color: fg.withValues(alpha: 0.65),
        ),
      );
    }

    if (widget.regionPiece != null) {
      return Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: EdgeInsets.all((cellSize * 0.06).clamp(2.0, 4.0)),
          child: SizedBox.square(
            dimension: (cellSize * 0.34).clamp(13.0, 24.0),
            child: FittedBox(
              child: Text(
                widget.regionPiece!.glyph,
                style: TextStyle(
                  height: 1.0,
                  color: fg.withValues(alpha: 0.72),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

class _WallPainter extends CustomPainter {
  const _WallPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const radius = Radius.circular(4);
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, radius);
    canvas.drawRRect(rrect, Paint()..color = const Color(0xFF8D6E63));
    canvas.save();
    canvas.clipRRect(rrect);
    final stripe = Paint()
      ..color = const Color(0xFF6D4C41)
      ..strokeWidth = math.max(2.0, size.width * 0.14);
    final step = stripe.strokeWidth * 2;
    for (double x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height, size.height),
        stripe,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WallPainter oldDelegate) => false;
}
