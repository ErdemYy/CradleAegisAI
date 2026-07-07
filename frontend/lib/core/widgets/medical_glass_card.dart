import 'dart:ui';

import 'package:cradle_aegis_ai/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

class PremiumGlassCard extends StatelessWidget {
  const PremiumGlassCard({
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius = 18,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _GlassEdgePainter(borderRadius: borderRadius),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.02),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.032),
                  Colors.white.withValues(alpha: 0.010),
                ],
              ),
              backgroundBlendMode: BlendMode.overlay,
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.05),
                width: 0.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.50),
                  blurRadius: 44,
                  spreadRadius: -18,
                  offset: const Offset(0, 22),
                ),
              ],
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

class MedicalGlassCard extends PremiumGlassCard {
  const MedicalGlassCard({
    required super.child,
    super.padding,
    super.borderRadius,
    super.key,
  });
}

class _GlassEdgePainter extends CustomPainter {
  const _GlassEdgePainter({required this.borderRadius});

  final double borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(borderRadius));
    canvas.clipRRect(rrect);

    final topPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0x18FFFFFF), Color(0x00FFFFFF)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, 0.8));

    final leftPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x14FFFFFF), Color(0x00FFFFFF)],
      ).createShader(Rect.fromLTWH(0, 0, 0.8, size.height));

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.11),
          CradleColors.emerald.withValues(alpha: 0.055),
          const Color(0x00FFFFFF),
        ],
      ).createShader(rect);

    canvas
      ..drawRect(Rect.fromLTWH(0, 0, size.width, 0.8), topPaint)
      ..drawRect(Rect.fromLTWH(0, 0, 0.8, size.height), leftPaint)
      ..drawRRect(rrect.deflate(0.25), rimPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
