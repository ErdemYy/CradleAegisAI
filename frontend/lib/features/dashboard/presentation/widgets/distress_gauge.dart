import 'dart:math';

import 'package:cradle_aegis_ai/core/theme/app_colors.dart';
import 'package:cradle_aegis_ai/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

class DistressGauge extends StatelessWidget {
  const DistressGauge({required this.score, super.key});

  final int score;

  Color get _scoreColor {
    if (score >= 72) {
      return CradleColors.distress;
    }
    if (score >= 45) {
      return CradleColors.amethyst;
    }
    return CradleColors.emerald;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 212,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _GaugePainter(progress: score / 100, color: _scoreColor),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                score.toString(),
                style: CradleTextStyles.telemetry(size: 62),
              ),
              const SizedBox(height: 7),
              Text(
                'Clinical Distress Index',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = min(size.width, size.height) / 2 - 10;
    const start = -pi * 1.2;
    const sweep = pi * 1.4;
    final track = Paint()
      ..color = CradleColors.slate.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;
    final active = Paint()
      ..shader = SweepGradient(
        startAngle: start,
        endAngle: start + sweep,
        colors: [CradleColors.emerald, CradleColors.amethyst, color],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;

    canvas
      ..drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep,
        false,
        track,
      )
      ..drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep * progress.clamp(0, 1),
        false,
        active,
      );
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
