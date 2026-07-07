import 'package:cradle_aegis_ai/core/providers/medical_config_provider.dart';
import 'package:cradle_aegis_ai/core/providers/websocket_provider.dart';
import 'package:cradle_aegis_ai/core/theme/app_colors.dart';
import 'package:cradle_aegis_ai/core/theme/app_theme.dart';
import 'package:cradle_aegis_ai/core/widgets/medical_glass_card.dart';
import 'package:cradle_aegis_ai/core/widgets/premium_medical_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MedicalConfigScreen extends ConsumerWidget {
  const MedicalConfigScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(medicalConfigProvider);

    return PremiumMedicalScaffold(
      title: 'Medical Config',
      currentIndex: 3,
      child: SingleChildScrollView(
        child: Column(
          children: [
            MedicalGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Inference Sensitivity',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 22),
                  _ConfigSlider(
                    icon: Icons.auto_awesome_motion_rounded,
                    label: 'Micro-mimic gain',
                    value: config.microMimicGain,
                    min: 0,
                    max: 2,
                    divisions: 200,
                    display: '${(config.microMimicGain * 100).round()}%',
                    onChanged: (value) {
                      ref
                          .read(medicalConfigProvider.notifier)
                          .setMicroMimicGain(value);
                      _pushConfig(ref);
                    },
                  ),
                  const SizedBox(height: 20),
                  _ConfigSlider(
                    icon: Icons.notification_important_rounded,
                    label: 'Alarm threshold',
                    value: config.alarmThreshold.toDouble(),
                    min: 30,
                    max: 95,
                    divisions: 65,
                    display: config.alarmThreshold.toString(),
                    onChanged: (value) {
                      ref
                          .read(medicalConfigProvider.notifier)
                          .setAlarmThreshold(value);
                      _pushConfig(ref);
                    },
                  ),
                  const SizedBox(height: 20),
                  _ConfigSlider(
                    icon: Icons.speed_rounded,
                    label: 'Frame sampling',
                    value: config.frameSamplingFps.toDouble(),
                    min: 1,
                    max: 30,
                    divisions: 29,
                    display: '${config.frameSamplingFps} fps',
                    onChanged: (value) {
                      ref
                          .read(medicalConfigProvider.notifier)
                          .setFrameSamplingFps(value);
                      _pushConfig(ref);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            MedicalGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Security Posture',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  _ConfigSwitch(
                    icon: Icons.lock_rounded,
                    label: 'Encrypted transport',
                    value: config.encryptedTransport,
                    onChanged: (value) {
                      ref
                          .read(medicalConfigProvider.notifier)
                          .setEncryptedTransport(value);
                      _pushConfig(ref);
                    },
                  ),
                  const Divider(color: CradleColors.line, height: 28),
                  _ConfigSwitch(
                    icon: Icons.shield_rounded,
                    label: 'Fail-closed stream state',
                    value: config.failClosedStream,
                    onChanged: (value) {
                      ref
                          .read(medicalConfigProvider.notifier)
                          .setFailClosedStream(value);
                      _pushConfig(ref);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            MedicalGlassCard(
              child: Row(
                children: [
                  const Icon(Icons.memory_rounded, color: CradleColors.emerald),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'RAM-only frame pipeline',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Text('Bound', style: CradleTextStyles.telemetry(size: 22)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _pushConfig(WidgetRef ref) {
    ref
        .read(webSocketProvider.notifier)
        .sendConfigUpdate(ref.read(medicalConfigProvider));
  }
}

class _ConfigSlider extends StatelessWidget {
  const _ConfigSlider({
    required this.icon,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.display,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, color: CradleColors.amethyst, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Text(display, style: CradleTextStyles.telemetry(size: 22)),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _ConfigSwitch extends StatelessWidget {
  const _ConfigSwitch({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: CradleColors.emerald, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.titleMedium),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}
