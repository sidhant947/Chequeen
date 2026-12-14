import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chequeen/core/theme.dart';

class TangibleButton extends StatefulWidget {
  const TangibleButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isSecondary = false,
    this.height = 46,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
  });

  final String text;
  final VoidCallback? onPressed;
  final bool isSecondary;
  final double height;
  final Color? backgroundColor;
  final Color? textColor;
  final Color? borderColor;

  @override
  State<TangibleButton> createState() => _TangibleButtonState();
}

class _TangibleButtonState extends State<TangibleButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final isInteractive = widget.onPressed != null;
    final isPressedNow = _isPressed && isInteractive;

    final Color buttonBg =
        widget.backgroundColor ??
        (widget.isSecondary ? AppColors.surface : AppColors.primary);

    final Color textColor = widget.textColor ?? AppColors.headingDark;
    final Color borderColor = widget.borderColor ?? AppColors.border;

    return GestureDetector(
      onTapDown: (_) {
        if (isInteractive) {
          setState(() => _isPressed = true);
          HapticFeedback.lightImpact();
        }
      },
      onTapUp: (_) {
        if (isInteractive) {
          setState(() => _isPressed = false);
          if (widget.onPressed != null) widget.onPressed!();
        }
      },
      onTapCancel: () {
        if (isInteractive) setState(() => _isPressed = false);
      },
      child: AnimatedScale(
        scale: isPressedNow ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 80),
        curve: Curves.easeOut,
        child: AnimatedSlide(
          offset: isPressedNow ? const Offset(0, 0.035) : Offset.zero,
          duration: const Duration(milliseconds: 80),
          curve: Curves.easeOut,
          child: Container(
            height: widget.height,
            width: double.infinity,
            decoration: BoxDecoration(
              color: isPressedNow ? buttonBg.withValues(alpha: 0.8) : buttonBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isPressedNow
                    ? borderColor.withValues(alpha: 0.8)
                    : borderColor,
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0x66000000),
                  offset: Offset(0, isPressedNow ? 1 : 3),
                  blurRadius: isPressedNow ? 2 : 6,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              widget.text,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: isPressedNow
                    ? textColor.withValues(alpha: 0.8)
                    : textColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CrossWidget extends StatelessWidget {
  const CrossWidget({
    super.key,
    required this.size,
    this.color = const Color(0xFFFFFFFF),
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: CrossPainter(color: color)),
      ),
    );
  }
}

class CrossPainter extends CustomPainter {
  const CrossPainter({required this.color});

  final Color color;
  static const double strokeWidthRatio = 0.22;
  static const Color shadowColor = Color(0x99000000);

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * strokeWidthRatio;
    final padding = strokeWidth * 0.7;

    final p1 = Offset(padding, padding);
    final p2 = Offset(size.width - padding, size.height - padding);
    final p3 = Offset(size.width - padding, padding);
    final p4 = Offset(padding, size.height - padding);

    if (shadowColor.a > 0) {
      final dropOffset = Offset(0, size.height * 0.05);
      final dropShadow = Paint()
        ..color = shadowColor
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      canvas.drawLine(p1 + dropOffset, p2 + dropOffset, dropShadow);
      canvas.drawLine(p3 + dropOffset, p4 + dropOffset, dropShadow);
    }

    final crossPaint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(p1, p2, crossPaint);
    canvas.drawLine(p3, p4, crossPaint);
  }

  @override
  bool shouldRepaint(covariant CrossPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class ConfettiOverlay extends StatefulWidget {
  const ConfettiOverlay({
    super.key,
    required this.active,
    required this.colors,
  });

  final bool active;
  final List<Color> colors;

  @override
  State<ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _ConfettiOverlayState extends State<ConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final List<_Particle> _particles = [];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _particles.addAll(_generateParticles(widget.colors));
  }

  @override
  void didUpdateWidget(covariant ConfettiOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _particles
        ..clear()
        ..addAll(_generateParticles(widget.colors));
      _controller.forward(from: 0.0);
    }
  }

  List<_Particle> _generateParticles(List<Color> palette) {
    final rng = math.Random();
    final colors = palette.isEmpty
        ? const [Color(0xFFFFCC00), Color(0xFF10B981), Color(0xFF2196F3)]
        : palette;
    final safePalette = [
      ...colors,
      const Color(0xFFFFCC00),
      const Color(0xFFFFFFFF),
    ];

    final particles = <_Particle>[];
    void emit({
      required double ox,
      required double oy,
      required double baseAngle,
      required double spread,
      required int count,
      required double minSpeed,
      required double maxSpeed,
    }) {
      for (var i = 0; i < count; i++) {
        final angle = baseAngle + (rng.nextDouble() - 0.5) * spread;
        final speed = minSpeed + rng.nextDouble() * (maxSpeed - minSpeed);
        particles.add(
          _Particle(
            ox: ox,
            oy: oy,
            vx: math.cos(angle) * speed,
            vy: math.sin(angle) * speed,
            size: 6 + rng.nextDouble() * 7,
            rotation: rng.nextDouble() * math.pi * 2,
            spin: (rng.nextDouble() - 0.5) * 14,
            sway: 0.6 + rng.nextDouble() * 1.8,
            phase: rng.nextDouble() * math.pi * 2,
            color: safePalette[rng.nextInt(safePalette.length)],
            shape: rng.nextInt(3),
          ),
        );
      }
    }

    emit(
      ox: 0.06,
      oy: 1.02,
      baseAngle: -1.25,
      spread: 0.9,
      count: 40,
      minSpeed: 0.55,
      maxSpeed: 1.15,
    );
    emit(
      ox: 0.94,
      oy: 1.02,
      baseAngle: -1.9,
      spread: 0.9,
      count: 40,
      minSpeed: 0.55,
      maxSpeed: 1.15,
    );
    emit(
      ox: 0.5,
      oy: 0.3,
      baseAngle: -math.pi / 2,
      spread: 2.4,
      count: 45,
      minSpeed: 0.25,
      maxSpeed: 0.7,
    );
    return particles;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (_controller.isDismissed || _controller.isCompleted) {
            return const SizedBox.shrink();
          }
          return CustomPaint(
            size: Size.infinite,
            painter: _ConfettiPainter(
              progress: _controller.value,
              particles: _particles,
            ),
          );
        },
      ),
    );
  }
}

class _Particle {
  const _Particle({
    required this.ox,
    required this.oy,
    required this.vx,
    required this.vy,
    required this.size,
    required this.rotation,
    required this.spin,
    required this.sway,
    required this.phase,
    required this.color,
    required this.shape,
  });

  final double ox;
  final double oy;
  final double vx;
  final double vy;
  final double size;
  final double rotation;
  final double spin;
  final double sway;
  final double phase;
  final Color color;
  final int shape;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.progress, required this.particles});

  final double progress;
  final List<_Particle> particles;

  static const double _gravity = 1.5;
  static const double _timeScale = 2.2;
  static const double _fadeStart = 0.55;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress * _timeScale;
    final opacity = progress < _fadeStart
        ? 1.0
        : (1.0 - (progress - _fadeStart) / (1.0 - _fadeStart)).clamp(0.0, 1.0);

    for (final p in particles) {
      final sway = math.sin(t * p.sway + p.phase) * 0.03;
      final x = (p.ox + p.vx * t + sway) * size.width;
      final y = (p.oy + p.vy * t + 0.5 * _gravity * t * t) * size.height;
      if (y > size.height + 40) continue;

      final paint = Paint()..color = p.color.withValues(alpha: opacity);
      final flutter = (math.cos(t * 4 * p.sway + p.phase) * 0.45 + 0.55).clamp(
        0.15,
        1.0,
      );

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rotation + p.spin * t);
      canvas.scale(flutter, 1.0);

      switch (p.shape) {
        case 0:
          canvas.drawCircle(Offset.zero, p.size * 0.42, paint);
        case 1:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: p.size,
                height: p.size * 0.55,
              ),
              const Radius.circular(1.5),
            ),
            paint,
          );
        default:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: p.size * 0.38,
                height: p.size * 1.1,
              ),
              const Radius.circular(1.0),
            ),
            paint,
          );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
