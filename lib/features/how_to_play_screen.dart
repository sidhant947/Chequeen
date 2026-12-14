import 'package:material_ui/material_ui.dart';
import 'package:chequeen/core/theme.dart';
import 'package:chequeen/core/widgets.dart';

class HowToPlayView extends StatelessWidget {
  const HowToPlayView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.border, width: 1.0),
                      ),
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: AppColors.headingDark,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        'How to Play',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(color: AppColors.headingDark),
                      ),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 28, 24),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    _step(
                      context,
                      1,
                      'One Piece Per Colour',
                      'Every coloured region owns exactly one piece. Its faint symbol shows what must go there. Place that piece somewhere inside its own region.',
                      Icons.palette_rounded,
                    ),
                    const SizedBox(height: 20),
                    _step(
                      context,
                      2,
                      'No Attacks',
                      'No piece may attack another. A piece is in check if any other piece can reach its square.',
                      Icons.block_rounded,
                    ),
                    const SizedBox(height: 20),
                    _step(
                      context,
                      3,
                      'Know The Pieces',
                      'Rooks slide along rows and columns. Bishops slide on diagonals. Queens do both. Kings attack all eight neighbours. Knights jump in an L.',
                      Icons.extension_rounded,
                    ),
                    const SizedBox(height: 20),
                    _step(
                      context,
                      4,
                      'Walls Block Sliders',
                      'Brick walls stop rooks, bishops and queens, and so does the first piece in their line. Knights jump over everything.',
                      Icons.grid_on_rounded,
                    ),
                    const SizedBox(height: 20),
                    _step(
                      context,
                      5,
                      'Place And Mark',
                      'Tap a square to place its region piece or lift it again. Hold a square to mark an X on cells you have ruled out.',
                      Icons.touch_app_rounded,
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: TangibleButton(
                text: 'Got It!',
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _step(
    BuildContext context,
    int num,
    String title,
    String desc,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 1.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border, width: 1.0),
            ),
            child: Center(
              child: Icon(icon, color: AppColors.headingDark, size: 20),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Rule $num',
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: AppColors.subtext),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: AppColors.headingDark),
                ),
                const SizedBox(height: 8),
                Text(
                  desc,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.subtext, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
