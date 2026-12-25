import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';

import 'package:chequeen/core/models.dart';
import 'package:chequeen/core/theme.dart';
import 'package:chequeen/core/widgets.dart';
import 'package:chequeen/features/game_screen.dart';
import 'package:chequeen/features/how_to_play_screen.dart';
import 'package:chequeen/features/levels_screen.dart';
import 'package:chequeen/features/settings_screen.dart';
import 'package:chequeen/features/home_controller.dart';

class HomeView extends ConsumerStatefulWidget {
  const HomeView({super.key});

  @override
  ConsumerState<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends ConsumerState<HomeView> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(homeViewModelProvider.notifier).loadProgress(),
    );
  }

  Future<void> _launchUrl(String urlString) async {
    final Uri url = Uri.parse(urlString);
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      throw Exception('Could not launch $url');
    }
  }

  Widget _circleButton({
    required IconData icon,
    required VoidCallback onTap,
    double iconSize = 20,
    Color? iconColor,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border, width: 1.0),
        ),
        child: Icon(
          icon,
          size: iconSize,
          color: iconColor ?? AppColors.headingDark,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(homeViewModelProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _circleButton(
                    icon: Icons.star_rounded,
                    iconColor: const Color(0xFFFFCC00),
                    onTap: () =>
                        _launchUrl('https://github.com/sidhant947/Chequeen'),
                  ),
                  if (state.progress != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: AppColors.border, width: 1.0),
                      ),
                      child: Text(
                        'Level ${state.progress!.currentLevel}',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: AppColors.headingDark),
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                  _circleButton(
                    icon: Icons.favorite_rounded,
                    iconColor: const Color(0xFFEF4444),
                    onTap: _openKoFiUrl,
                  ),
                ],
              ),
              const Spacer(flex: 3),

              Text(
                'Chequeen',
                style: Theme.of(context).textTheme.displayMedium
                    ?.copyWith(color: const Color(0xFFFFCC00)),
              ),
              const SizedBox(height: 4),
              Text(
                'Chess meets Sudoku',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: AppColors.subtext),
              ),

              const Spacer(flex: 4),

              TangibleButton(
                text:
                    state.progress == null || state.progress!.currentLevel <= 1
                    ? 'Start Game'
                    : 'Continue',
                onPressed: state.isLoading
                    ? null
                    : () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => GameView(
                              levelNumber: state.progress?.currentLevel ?? 1,
                            ),
                          ),
                        );
                        ref.read(homeViewModelProvider.notifier).loadProgress();
                      },
              ),

              const SizedBox(height: 12),

              Builder(
                builder: (context) {
                  final now = DateTime.now();
                  final progress = state.progress;
                  final doneToday = progress?.isDailyCompletedOn(now) ?? false;
                  final streak = progress?.dailyStreak ?? 0;
                  final streakTag = streak > 0 ? ' • ${streak}d 🔥' : '';
                  final label = doneToday
                      ? '✓ Daily Challenge$streakTag'
                      : 'Daily Challenge$streakTag';
                  return TangibleButton(
                    text: label,
                    isSecondary: true,
                    textColor: doneToday ? AppColors.subtext : null,
                    onPressed: (state.isLoading || doneToday)
                        ? null
                        : () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => GameView(
                                  levelNumber: 0,
                                  isRandom: true,
                                  isDaily: true,
                                  randomSeed: UserProgress.dailySeed(now),
                                  randomDifficulty: '6x6',
                                ),
                              ),
                            );
                            ref
                                .read(homeViewModelProvider.notifier)
                                .loadProgress();
                          },
                  );
                },
              ),

              const SizedBox(height: 12),

              TangibleButton(
                text: 'Select Level',
                isSecondary: true,
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const LevelSelectView(),
                    ),
                  );
                  ref.read(homeViewModelProvider.notifier).loadProgress();
                },
              ),

              const SizedBox(height: 12),

              TangibleButton(
                text: 'Random Puzzle',
                isSecondary: true,
                onPressed: () => _showDifficultyDialog(context),
              ),

              const SizedBox(height: 12),

              TangibleButton(
                text: 'How to Play',
                isSecondary: true,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const HowToPlayView(),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              TangibleButton(
                text: 'Settings',
                isSecondary: true,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const SettingsView()),
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _difficultyButton(BuildContext context, String label, String diff) {
    return TangibleButton(
      text: label,
      onPressed: () {
        Navigator.pop(context);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => GameView(
              levelNumber: 0,
              isRandom: true,
              randomDifficulty: diff,
            ),
          ),
        );
      },
    );
  }

  Future<void> _openKoFiUrl() async {
    final Uri uri = Uri.parse('https://ko-fi.com/sidhant947');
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

  void _showDifficultyDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border, width: 1.0),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Choose Difficulty',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(color: AppColors.headingDark),
                ),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Play a dynamically generated Chequeen puzzle.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.subtext),
                ),
              ),
              const SizedBox(height: 24),
              Column(
                children: [
                  _difficultyButton(context, 'Easy', '4x4'),
                  const SizedBox(height: 12),
                  _difficultyButton(context, 'Medium', '6x6'),
                  const SizedBox(height: 12),
                  _difficultyButton(context, 'Hard', '8x8'),
                ],
              ),
              const SizedBox(height: 20),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Cancel',
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: AppColors.subtext),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
