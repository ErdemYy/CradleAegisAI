import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:cradle_aegis_ai/core/providers/medical_config_provider.dart';
import 'package:cradle_aegis_ai/core/providers/voice_command_provider.dart';
import 'package:cradle_aegis_ai/core/providers/websocket_provider.dart';
import 'package:cradle_aegis_ai/core/theme/app_colors.dart';
import 'package:cradle_aegis_ai/core/widgets/medical_glass_card.dart';
import 'package:cradle_aegis_ai/services/session_report_exporter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class PremiumMedicalScaffold extends ConsumerStatefulWidget {
  const PremiumMedicalScaffold({
    required this.title,
    required this.currentIndex,
    required this.child,
    this.crisisMode = false,
    this.onVoiceMockStream,
    super.key,
  });

  final String title;
  final int currentIndex;
  final Widget child;
  final bool crisisMode;
  final VoidCallback? onVoiceMockStream;

  @override
  ConsumerState<PremiumMedicalScaffold> createState() =>
      _PremiumMedicalScaffoldState();
}

class _PremiumMedicalScaffoldState extends ConsumerState<PremiumMedicalScaffold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _gridController;
  bool _voiceExporting = false;
  String? _voiceExportMessage;

  @override
  void initState() {
    super.initState();
    _gridController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    )..repeat();
  }

  @override
  void dispose() {
    _gridController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final voiceState = ref.watch(voiceCommandProvider);

    ref.listen<VoiceHudState>(voiceCommandProvider, (previous, next) {
      final command = next.lastCommand;
      if (command == null || previous?.lastCommand?.id == command.id) {
        return;
      }
      switch (command.type) {
        case VoiceCommandType.exportReport:
          unawaited(_exportSessionByVoice());
          break;
        case VoiceCommandType.mockStream:
          _activateMockStreamByVoice();
          break;
      }
    });

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: _CyberGridBackdrop(
              controller: _gridController,
              crisisMode: widget.crisisMode,
            ),
          ),
          SafeArea(
            child: Stack(
              children: [
                Positioned(
                  top: 8,
                  left: 16,
                  right: 16,
                  child: _VoiceHud(
                    state: voiceState,
                    phase: _gridController,
                    exportMessage: _voiceExportMessage,
                    exporting: _voiceExporting,
                  ),
                ),
                Positioned(
                  top: 64,
                  left: 16,
                  right: 16,
                  child: _TopHud(title: widget.title),
                ),
                Positioned.fill(
                  top: 126,
                  bottom: 112,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: widget.child,
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 24,
                  child: Center(
                    child: _FloatingPillNav(currentIndex: widget.currentIndex),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _exportSessionByVoice() async {
    if (_voiceExporting) {
      return;
    }
    final samples = ref.read(webSocketProvider).sessionSamples;
    if (samples.isEmpty) {
      setState(() {
        _voiceExportMessage = 'No session samples';
      });
      return;
    }

    setState(() {
      _voiceExporting = true;
      _voiceExportMessage = 'Exporting report';
    });

    try {
      final path = await exportClinicalSessionReport(samples);
      if (!mounted) {
        return;
      }
      setState(() {
        _voiceExportMessage = 'Saved: $path';
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _voiceExportMessage = 'Export failed';
      });
    } finally {
      if (mounted) {
        setState(() {
          _voiceExporting = false;
        });
      }
    }
  }

  void _activateMockStreamByVoice() {
    final handler = widget.onVoiceMockStream;
    if (handler != null) {
      handler();
      return;
    }
    final config = ref.read(medicalConfigProvider);
    unawaited(
      ref.read(webSocketProvider.notifier).startBackendMockStream(config),
    );
  }
}

class _VoiceHud extends StatelessWidget {
  const _VoiceHud({
    required this.state,
    required this.phase,
    required this.exporting,
    this.exportMessage,
  });

  final VoiceHudState state;
  final Animation<double> phase;
  final bool exporting;
  final String? exportMessage;

  @override
  Widget build(BuildContext context) {
    final active = state.wakeActive || state.listening;
    final message = exporting
        ? 'Exporting report'
        : exportMessage ?? state.message ?? state.transcript;

    return PremiumGlassCard(
      borderRadius: 999,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active
                  ? CradleColors.emerald.withValues(alpha: 0.10)
                  : CradleColors.slate.withValues(alpha: 0.08),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: CradleColors.emerald.withValues(alpha: 0.28),
                        blurRadius: 30,
                        spreadRadius: -12,
                      ),
                    ]
                  : const [],
              border: Border.all(
                color: active
                    ? CradleColors.emerald.withValues(alpha: 0.42)
                    : CradleColors.slate.withValues(alpha: 0.18),
              ),
            ),
            child: SizedBox.square(
              dimension: 34,
              child: Icon(
                state.available
                    ? Icons.graphic_eq_rounded
                    : Icons.mic_off_rounded,
                color: active ? CradleColors.emerald : CradleColors.slate,
                size: 19,
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 84,
            height: 28,
            child: AnimatedBuilder(
              animation: phase,
              builder: (context, child) {
                return CustomPaint(
                  painter: _VoiceWaveformPainter(
                    phase: phase.value,
                    active: state.wakeActive,
                    soundLevel: state.soundLevel,
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: state.wakeActive
                    ? CradleColors.emerald
                    : CradleColors.platinum,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VoiceWaveformPainter extends CustomPainter {
  const _VoiceWaveformPainter({
    required this.phase,
    required this.active,
    required this.soundLevel,
  });

  final double phase;
  final bool active;
  final double soundLevel;

  @override
  void paint(Canvas canvas, Size size) {
    final bars = 18;
    final gap = size.width / bars;
    final base = active ? 0.34 + (soundLevel * 0.66) : 0.20;
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.1
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: active ? 0.70 : 0.18),
          CradleColors.emerald.withValues(alpha: active ? 0.72 : 0.22),
        ],
      ).createShader(Offset.zero & size);

    for (var index = 0; index < bars; index += 1) {
      final x = (index + 0.5) * gap;
      final wave = sin((phase * pi * 4.4) + (index * 0.72));
      final height = size.height * (0.16 + ((wave.abs() * 0.72) * base));
      canvas.drawLine(
        Offset(x, (size.height - height) / 2),
        Offset(x, (size.height + height) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _VoiceWaveformPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.active != active ||
        oldDelegate.soundLevel != soundLevel;
  }
}

class _TopHud extends StatelessWidget {
  const _TopHud({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return PremiumGlassCard(
      borderRadius: 999,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: CradleColors.emerald.withValues(alpha: 0.10),
              boxShadow: [
                BoxShadow(
                  color: CradleColors.emerald.withValues(alpha: 0.32),
                  blurRadius: 30,
                  spreadRadius: -12,
                ),
              ],
              border: Border.all(
                color: CradleColors.emerald.withValues(alpha: 0.36),
              ),
            ),
            child: const SizedBox.square(
              dimension: 36,
              child: Icon(
                Icons.monitor_heart_rounded,
                color: CradleColors.emerald,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const Tooltip(
            message: 'Verified shell',
            child: Icon(
              Icons.verified_user_rounded,
              color: CradleColors.platinum,
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingPillNav extends StatelessWidget {
  const _FloatingPillNav({required this.currentIndex});

  final int currentIndex;

  static const _tabs = [
    _PillTab(icon: Icons.sensors_rounded, label: 'Live', route: '/'),
    _PillTab(
      icon: Icons.area_chart_rounded,
      label: 'Telemetry',
      route: '/analytics',
    ),
    _PillTab(icon: Icons.grid_view_rounded, label: 'Ward', route: '/ward'),
    _PillTab(icon: Icons.tune_rounded, label: 'Config', route: '/settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final width = min(MediaQuery.sizeOf(context).width - 32, 430.0);

    return SizedBox(
      width: width,
      height: 72,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
          child: CustomPaint(
            foregroundPainter: _PillRimPainter(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: Colors.white.withValues(alpha: 0.02),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.05),
                  width: 0.5,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    for (var index = 0; index < _tabs.length; index += 1)
                      Expanded(
                        child: _PillNavButton(
                          tab: _tabs[index],
                          selected: index == currentIndex,
                          onTap: () => context.go(_tabs[index].route),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillNavButton extends StatelessWidget {
  const _PillNavButton({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final _PillTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? CradleColors.emerald : CradleColors.slate;

    return Tooltip(
      message: tab.label,
      child: Semantics(
        button: true,
        selected: selected,
        label: tab.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedScale(
            scale: selected ? 1.05 : 1,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutExpo,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: selected
                    ? CradleColors.emerald.withValues(alpha: 0.08)
                    : const Color(0x00000000),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: CradleColors.emerald.withValues(alpha: 0.30),
                          blurRadius: 34,
                          spreadRadius: -14,
                        ),
                      ]
                    : const [],
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(tab.icon, color: color, size: 23),
                    const SizedBox(height: 3),
                    Text(
                      tab.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: selected ? CradleColors.platinum : color,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillTab {
  const _PillTab({
    required this.icon,
    required this.label,
    required this.route,
  });

  final IconData icon;
  final String label;
  final String route;
}

class _CyberGridBackdrop extends StatelessWidget {
  const _CyberGridBackdrop({
    required this.controller,
    required this.crisisMode,
  });

  final AnimationController controller;
  final bool crisisMode;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return TweenAnimationBuilder<Color?>(
          tween: ColorTween(
            end: crisisMode ? CradleColors.distress : CradleColors.emerald,
          ),
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutExpo,
          builder: (context, accent, child) {
            final gridAccent = accent ?? CradleColors.emerald;
            return Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _ObsidianPainter(accent: gridAccent),
                  ),
                ),
                Positioned(
                  left: -constraints.maxWidth * 0.52,
                  right: -constraints.maxWidth * 0.52,
                  bottom: -constraints.maxHeight * 0.24,
                  height: constraints.maxHeight * 1.02,
                  child: AnimatedBuilder(
                    animation: controller,
                    builder: (context, child) {
                      return Transform(
                        alignment: Alignment.bottomCenter,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.001)
                          ..rotateX(1.1),
                        child: CustomPaint(
                          painter: _PerspectiveGridPainter(
                            phase: controller.value,
                            accent: gridAccent,
                          ),
                          child: const SizedBox.expand(),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _ObsidianPainter extends CustomPainter {
  const _ObsidianPainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = CradleColors.obsidian);

    final upperGlow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.52),
        radius: 1.05,
        colors: [
          accent.withValues(alpha: 0.09),
          CradleColors.anthracite.withValues(alpha: 0.72),
          const Color(0x00000000),
        ],
        stops: const [0, 0.56, 1],
      ).createShader(rect);
    final lowerDepth = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0x00000000),
          CradleColors.anthracite.withValues(alpha: 0.62),
          CradleColors.obsidian,
        ],
      ).createShader(rect);

    canvas
      ..drawRect(rect, upperGlow)
      ..drawRect(rect, lowerDepth);
  }

  @override
  bool shouldRepaint(covariant _ObsidianPainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}

class _PerspectiveGridPainter extends CustomPainter {
  const _PerspectiveGridPainter({required this.phase, required this.accent});

  final double phase;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final spacing = max(34.0, size.shortestSide / 15);
    final drift = phase * spacing;

    final majorPaint = Paint()
      ..color = accent.withValues(alpha: 0.085)
      ..strokeWidth = 0.65;
    final minorPaint = Paint()
      ..color = CradleColors.slate.withValues(alpha: 0.045)
      ..strokeWidth = 0.45;
    final glowPaint = Paint()
      ..color = accent.withValues(alpha: 0.060)
      ..strokeWidth = 2.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

    for (var x = -spacing * 4; x <= size.width + spacing * 4; x += spacing) {
      final index = ((x + spacing * 4) / spacing).round();
      final paint = index.isEven ? majorPaint : minorPaint;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      if (index % 6 == 0) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), glowPaint);
      }
    }

    for (
      var y = -spacing * 4 + drift;
      y <= size.height + spacing * 4;
      y += spacing
    ) {
      final index = ((y - drift + spacing * 4) / spacing).round();
      final paint = index.isEven ? majorPaint : minorPaint;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      if (index % 6 == 0) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), glowPaint);
      }
    }

    final horizonPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          const Color(0x0000BFA5),
          accent.withValues(alpha: 0.16),
          const Color(0x0000BFA5),
        ],
      ).createShader(Rect.fromLTWH(0, size.height * 0.2, size.width, 40));
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.2, size.width, 40),
      horizonPaint,
    );

    final vignette = Paint()
      ..shader = RadialGradient(
        radius: 0.95,
        colors: [const Color(0x00000000), CradleColors.obsidian],
        stops: const [0.58, 1],
      ).createShader(rect);
    canvas.drawRect(rect, vignette);
  }

  @override
  bool shouldRepaint(covariant _PerspectiveGridPainter oldDelegate) {
    return oldDelegate.phase != phase || oldDelegate.accent != accent;
  }
}

class _PillRimPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(999));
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

    canvas
      ..drawRect(Rect.fromLTWH(0, 0, size.width, 0.8), topPaint)
      ..drawRect(Rect.fromLTWH(0, 0, 0.8, size.height), leftPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
