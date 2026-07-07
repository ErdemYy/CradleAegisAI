import 'dart:math';

import 'package:cradle_aegis_ai/core/providers/websocket_provider.dart';
import 'package:cradle_aegis_ai/core/theme/app_colors.dart';
import 'package:cradle_aegis_ai/core/theme/app_theme.dart';
import 'package:cradle_aegis_ai/core/widgets/medical_glass_card.dart';
import 'package:cradle_aegis_ai/core/widgets/premium_medical_scaffold.dart';
import 'package:cradle_aegis_ai/services/session_report_document.dart';
import 'package:cradle_aegis_ai/services/session_report_exporter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TelemetryHistoryScreen extends ConsumerStatefulWidget {
  const TelemetryHistoryScreen({super.key});

  @override
  ConsumerState<TelemetryHistoryScreen> createState() =>
      _TelemetryHistoryScreenState();
}

class _TelemetryHistoryScreenState
    extends ConsumerState<TelemetryHistoryScreen> {
  bool _exporting = false;
  String? _exportMessage;

  @override
  Widget build(BuildContext context) {
    final samples = ref.watch(
      webSocketProvider.select((state) => state.sessionSamples),
    );
    final summary = summarizeClinicalSession(samples);

    return PremiumMedicalScaffold(
      title: 'Telemetry History',
      currentIndex: 1,
      child: SingleChildScrollView(
        child: Column(
          children: [
            MedicalGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Distress Curve',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      Text(
                        _formatDuration(summary.duration),
                        style: CradleTextStyles.telemetry(
                          size: 22,
                          color: CradleColors.emerald,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 250,
                    child: _DistressLineChart(samples: samples),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _HistoryMetric(
                    label: 'Peak CDI',
                    value: summary.peakCdi.toString(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _HistoryMetric(
                    label: 'Mean CDI',
                    value: summary.meanCdi.toStringAsFixed(1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _ExportSessionCard(
              exporting: _exporting,
              message: _exportMessage,
              onPressed: samples.isEmpty ? null : () => _export(samples),
            ),
            const SizedBox(height: 14),
            MedicalGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Clinical Bands',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  const _BandRow(
                    color: CradleColors.emerald,
                    label: '0-40',
                    value: 'Stable',
                  ),
                  const SizedBox(height: 12),
                  const _BandRow(
                    color: CradleColors.amethyst,
                    label: '40-70',
                    value: 'Elevated',
                  ),
                  const SizedBox(height: 12),
                  const _BandRow(
                    color: CradleColors.distress,
                    label: '70-100',
                    value: 'Critical',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _export(List<ClinicalSample> samples) async {
    setState(() {
      _exporting = true;
      _exportMessage = null;
    });

    try {
      final path = await exportClinicalSessionReport(samples);
      if (!mounted) {
        return;
      }
      setState(() {
        _exportMessage = 'Saved: $path';
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _exportMessage = 'Export failed';
      });
    } finally {
      if (mounted) {
        setState(() {
          _exporting = false;
        });
      }
    }
  }
}

class _DistressLineChart extends StatelessWidget {
  const _DistressLineChart({required this.samples});

  final List<ClinicalSample> samples;
  static const _eventGold = CradleColors.amethyst;

  @override
  Widget build(BuildContext context) {
    final chartSamples = samples.isEmpty ? _emptySamples() : samples;
    final first = chartSamples.first.timestamp;
    final eventByX = <double, ClinicalSample>{};
    final spots = <FlSpot>[];
    for (final sample in chartSamples) {
      final x = sample.timestamp.difference(first).inMilliseconds / 1000;
      spots.add(FlSpot(x, sample.score.toDouble()));
      if (sample.event != null) {
        eventByX[x] = sample;
      }
    }
    final maxX = max(1.0, spots.last.x);

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: 0,
        maxY: 100,
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: CradleColors.platinum.withValues(alpha: 0.07),
              strokeWidth: 1,
            );
          },
        ),
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          handleBuiltInTouches: true,
          touchTooltipData: LineTouchTooltipData(
            tooltipRoundedRadius: 14,
            tooltipPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 9,
            ),
            getTooltipColor: (_) =>
                CradleColors.obsidian.withValues(alpha: 0.92),
            getTooltipItems: (touchedSpots) {
              return [
                for (final spot in touchedSpots)
                  if (eventByX[spot.x] case final sample?)
                    LineTooltipItem(
                      '${sample.event}\n${_formatClock(sample.timestamp)}',
                      Theme.of(context).textTheme.labelLarge!.copyWith(
                        color: _eventGold,
                        height: 1.35,
                      ),
                    )
                  else
                    LineTooltipItem(
                      'CDI ${spot.y.round()}',
                      Theme.of(context).textTheme.labelLarge!.copyWith(
                        color: CradleColors.platinum,
                      ),
                    ),
              ];
            },
          ),
        ),
        titlesData: const FlTitlesData(
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            preventCurveOverShooting: true,
            barWidth: 3,
            dotData: FlDotData(
              show: eventByX.isNotEmpty,
              checkToShowDot: (spot, barData) => eventByX.containsKey(spot.x),
              getDotPainter: (spot, percent, barData, index) {
                return FlDotCirclePainter(
                  radius: 6,
                  color: _eventGold,
                  strokeWidth: 2.5,
                  strokeColor: _eventGold.withValues(alpha: 0.34),
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  CradleColors.amethyst.withValues(alpha: 0.18),
                  CradleColors.emerald.withValues(alpha: 0.02),
                ],
              ),
            ),
            gradient: const LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                CradleColors.emerald,
                CradleColors.amethyst,
                CradleColors.distress,
              ],
              stops: [0.0, 0.4, 0.7],
            ),
          ),
        ],
      ),
    );
  }

  List<ClinicalSample> _emptySamples() {
    final now = DateTime.now();
    return [
      ClinicalSample(timestamp: now, score: 0),
      ClinicalSample(timestamp: now.add(const Duration(seconds: 1)), score: 0),
    ];
  }
}

class _HistoryMetric extends StatelessWidget {
  const _HistoryMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return MedicalGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 12),
          Text(value, style: CradleTextStyles.telemetry(size: 42)),
        ],
      ),
    );
  }
}

class _ExportSessionCard extends StatelessWidget {
  const _ExportSessionCard({
    required this.exporting,
    required this.message,
    required this.onPressed,
  });

  final bool exporting;
  final String? message;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return PremiumGlassCard(
      borderRadius: 22,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Export Clinical Session',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (message != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    message!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Tooltip(
            message: 'Export session PDF',
            child: GestureDetector(
              onTap: exporting ? null : onPressed,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: CradleColors.emerald.withValues(alpha: 0.12),
                  boxShadow: [
                    BoxShadow(
                      color: CradleColors.emerald.withValues(alpha: 0.32),
                      blurRadius: 24,
                      spreadRadius: -8,
                    ),
                  ],
                  border: Border.all(
                    color: CradleColors.emerald.withValues(alpha: 0.30),
                  ),
                ),
                child: SizedBox.square(
                  dimension: 46,
                  child: exporting
                      ? const Padding(
                          padding: EdgeInsets.all(13),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(
                          Icons.file_download_rounded,
                          color: CradleColors.emerald,
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BandRow extends StatelessWidget {
  const _BandRow({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            color: color,
          ),
          child: const SizedBox(width: 12, height: 34),
        ),
        const SizedBox(width: 12),
        Text(label, style: CradleTextStyles.telemetry(size: 26)),
        const SizedBox(width: 14),
        Expanded(
          child: Text(value, style: Theme.of(context).textTheme.titleMedium),
        ),
      ],
    );
  }
}

String _formatDuration(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds.remainder(60);
  return '${minutes}m ${seconds}s';
}

String _formatClock(DateTime timestamp) {
  return '${timestamp.hour.toString().padLeft(2, '0')}:'
      '${timestamp.minute.toString().padLeft(2, '0')}:'
      '${timestamp.second.toString().padLeft(2, '0')}';
}
