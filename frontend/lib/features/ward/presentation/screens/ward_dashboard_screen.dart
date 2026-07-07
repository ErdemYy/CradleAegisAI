import 'dart:async';
import 'dart:math';

import 'package:cradle_aegis_ai/core/providers/websocket_provider.dart';
import 'package:cradle_aegis_ai/core/theme/app_colors.dart';
import 'package:cradle_aegis_ai/core/theme/app_theme.dart';
import 'package:cradle_aegis_ai/core/widgets/medical_glass_card.dart';
import 'package:cradle_aegis_ai/core/widgets/premium_medical_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class WardDashboardScreen extends ConsumerStatefulWidget {
  const WardDashboardScreen({super.key});

  @override
  ConsumerState<WardDashboardScreen> createState() =>
      _WardDashboardScreenState();
}

class _WardDashboardScreenState extends ConsumerState<WardDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _alertController;
  Timer? _podTimer;
  int _tick = 0;
  final Random _random = Random(37);
  late List<_PodTelemetry> _mockPods;

  @override
  void initState() {
    super.initState();
    _alertController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 820),
    )..repeat(reverse: true);
    _mockPods = [
      _PodTelemetry.mock(name: 'Pod Beta', cdi: 42, bpm: 128),
      _PodTelemetry.mock(name: 'Pod Gamma', cdi: 57, bpm: 136),
      _PodTelemetry.mock(name: 'Pod Delta', cdi: 31, bpm: 121),
    ];
    _podTimer = Timer.periodic(const Duration(milliseconds: 780), (_) {
      _advanceMockPods();
    });
  }

  @override
  void dispose() {
    _podTimer?.cancel();
    _alertController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final telemetry = ref.watch(webSocketProvider).telemetry;
    final podAlpha = _PodTelemetry(
      name: 'Pod Alpha',
      cdi: telemetry.distressScore,
      bpm: telemetry.bpm,
      event: telemetry.event,
      live: true,
      connected: telemetry.status == 'ok',
    );
    final pods = [podAlpha, ..._mockPods];
    final criticalPods = _mockPods.where((pod) => pod.cdi >= 80).toList();
    final focusedPod = criticalPods.isEmpty ? null : criticalPods.first;

    return PremiumMedicalScaffold(
      title: 'Ward Command',
      currentIndex: 2,
      crisisMode: focusedPod != null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth < 420 ? 1 : 2;
          final rows = (pods.length / columns).ceil();
          final cardWidth =
              (constraints.maxWidth - (14 * (columns - 1))) / columns;
          final cardHeight = (constraints.maxHeight - (14 * (rows - 1))) / rows;
          final aspectRatio = max(0.78, cardWidth / max(160, cardHeight));

          return AnimatedBuilder(
            animation: _alertController,
            builder: (context, child) {
              return Stack(
                children: [
                  GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: pods.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: aspectRatio,
                    ),
                    itemBuilder: (context, index) {
                      final pod = pods[index];
                      return _WardPodCard(
                        pod: pod,
                        pulse: _alertController.value,
                        highlighted: pod.cdi >= 80,
                      );
                    },
                  ),
                  if (focusedPod != null)
                    Positioned.fill(
                      child: _FocusedPodOverlay(
                        pod: focusedPod,
                        pulse: _alertController.value,
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  void _advanceMockPods() {
    _tick += 1;
    setState(() {
      _mockPods = [
        for (var index = 0; index < _mockPods.length; index += 1)
          _nextPod(_mockPods[index], index),
      ];
    });
  }

  _PodTelemetry _nextPod(_PodTelemetry pod, int index) {
    final phase = (_tick * 0.42) + (index * 1.7);
    final crisisLift = index == 1 && _tick % 34 > 22 ? 34 : 0;
    final cdi =
        (pod.cdi +
                (sin(phase) * 7) +
                (_random.nextDouble() * 8) -
                3 +
                crisisLift)
            .round()
            .clamp(12, 96);
    final bpm = (118 + (cdi * 0.42) + (sin(phase * 0.7) * 9)).round().clamp(
      88,
      184,
    );
    return pod.copyWith(
      cdi: cdi,
      bpm: bpm,
      event: cdi >= 84 && _tick % 5 == 0 ? 'Deep Spasm' : null,
    );
  }
}

class _PodTelemetry {
  const _PodTelemetry({
    required this.name,
    required this.cdi,
    required this.bpm,
    required this.live,
    required this.connected,
    this.event,
  });

  factory _PodTelemetry.mock({
    required String name,
    required int cdi,
    required int bpm,
  }) {
    return _PodTelemetry(
      name: name,
      cdi: cdi,
      bpm: bpm,
      live: false,
      connected: true,
    );
  }

  final String name;
  final int cdi;
  final int bpm;
  final bool live;
  final bool connected;
  final String? event;

  _PodTelemetry copyWith({int? cdi, int? bpm, String? event}) {
    return _PodTelemetry(
      name: name,
      cdi: cdi ?? this.cdi,
      bpm: bpm ?? this.bpm,
      live: live,
      connected: connected,
      event: event,
    );
  }
}

class _FocusedPodOverlay extends StatelessWidget {
  const _FocusedPodOverlay({required this.pod, required this.pulse});

  final _PodTelemetry pod;
  final double pulse;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: CradleColors.obsidian.withValues(alpha: 0.54),
        ),
        child: Center(
          child: AnimatedScale(
            scale: 1.02 + (pulse * 0.04),
            duration: const Duration(milliseconds: 240),
            child: SizedBox(
              width: min(MediaQuery.sizeOf(context).width - 36, 560.0),
              child: _WardPodCard(
                pod: pod,
                pulse: pulse,
                highlighted: true,
                enlarged: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WardPodCard extends StatelessWidget {
  const _WardPodCard({
    required this.pod,
    required this.pulse,
    required this.highlighted,
    this.enlarged = false,
  });

  final _PodTelemetry pod;
  final double pulse;
  final bool highlighted;
  final bool enlarged;

  @override
  Widget build(BuildContext context) {
    final color = _scoreColor(pod.cdi);
    final alertAlpha = highlighted ? 0.18 + (pulse * 0.24) : 0.0;

    return PremiumGlassCard(
      borderRadius: enlarged ? 26 : 22,
      padding: EdgeInsets.all(enlarged ? 24 : 18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(enlarged ? 22 : 18),
          boxShadow: [
            if (highlighted)
              BoxShadow(
                color: CradleColors.distress.withValues(alpha: alertAlpha),
                blurRadius: 42,
                spreadRadius: -8,
              ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  pod.live ? Icons.videocam_rounded : Icons.memory_rounded,
                  color: pod.connected
                      ? CradleColors.emerald
                      : CradleColors.distress,
                  size: enlarged ? 26 : 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    pod.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                _PodStatusPill(
                  label: pod.connected
                      ? pod.live
                            ? 'LIVE'
                            : 'SYNTH'
                      : 'NO SIGNAL',
                  color: pod.connected
                      ? CradleColors.emerald
                      : CradleColors.distress,
                ),
              ],
            ),
            const Spacer(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  pod.cdi.toString().padLeft(2, '0'),
                  style:
                      CradleTextStyles.telemetry(
                        size: enlarged ? 72 : 48,
                        color: color,
                      ).copyWith(
                        shadows: [
                          Shadow(
                            color: color.withValues(alpha: 0.52),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: EdgeInsets.only(bottom: enlarged ? 10 : 7),
                  child: Text(
                    'CDI',
                    style: Theme.of(
                      context,
                    ).textTheme.labelLarge?.copyWith(color: CradleColors.slate),
                  ),
                ),
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      pod.bpm.toString(),
                      style: CradleTextStyles.telemetry(
                        size: enlarged ? 34 : 24,
                        color: CradleColors.emerald,
                      ),
                    ),
                    Text('BPM', style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: pod.cdi / 100,
                minHeight: 8,
                backgroundColor: CradleColors.platinum.withValues(alpha: 0.07),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            if (pod.event != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.emergency_recording_rounded,
                    color: CradleColors.amethyst,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      pod.event!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: CradleColors.amethyst,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Color _scoreColor(int score) {
    if (score >= 75) {
      return CradleColors.distress;
    }
    if (score >= 45) {
      return CradleColors.amethyst;
    }
    return CradleColors.emerald;
  }
}

class _PodStatusPill extends StatelessWidget {
  const _PodStatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withValues(alpha: 0.10),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(color: color, fontSize: 10),
        ),
      ),
    );
  }
}
