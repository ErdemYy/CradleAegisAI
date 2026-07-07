import 'dart:async';
import 'dart:ui';

import 'package:cradle_aegis_ai/core/providers/medical_config_provider.dart';
import 'package:cradle_aegis_ai/core/providers/websocket_provider.dart';
import 'package:cradle_aegis_ai/core/theme/app_colors.dart';
import 'package:cradle_aegis_ai/core/theme/app_theme.dart';
import 'package:cradle_aegis_ai/core/widgets/medical_glass_card.dart';
import 'package:cradle_aegis_ai/core/widgets/premium_medical_scaffold.dart';
import 'package:cradle_aegis_ai/features/dashboard/presentation/widgets/face_mesh_visor.dart';
import 'package:cradle_aegis_ai/services/camera_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LiveMonitorScreen extends ConsumerStatefulWidget {
  const LiveMonitorScreen({super.key});

  @override
  ConsumerState<LiveMonitorScreen> createState() => _LiveMonitorScreenState();
}

class _LiveMonitorScreenState extends ConsumerState<LiveMonitorScreen> {
  final CameraService _cameraService = CameraService(maxFps: 12);
  late final WebSocketController _webSocketController;
  Timer? _heartbeatTimer;
  bool _cameraBooting = false;
  bool _cameraActive = false;
  bool _uplinkSevered = false;
  String? _cameraError;

  @override
  void initState() {
    super.initState();
    _webSocketController = ref.read(webSocketProvider.notifier);
  }

  @override
  void dispose() {
    _heartbeatTimer?.cancel();
    unawaited(_cameraService.dispose());
    unawaited(_webSocketController.disconnect(startMock: true));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(medicalConfigProvider);
    _cameraService.setTargetFps(config.frameSamplingFps);

    ref.listen<int>(
      webSocketProvider.select((state) => state.telemetry.distressScore),
      (_, next) => _syncCrisisHaptics(next, ref.read(medicalConfigProvider)),
    );
    ref.listen<MedicalConfig>(medicalConfigProvider, (_, next) {
      _cameraService.setTargetFps(next.frameSamplingFps);
      _webSocketController.sendConfigUpdate(next);
      _syncCrisisHaptics(
        ref.read(webSocketProvider).telemetry.distressScore,
        next,
      );
    });
    ref.listen<WebSocketConnectionStatus>(
      webSocketProvider.select((state) => state.status),
      (_, next) {
        final shouldSeal =
            ref.read(medicalConfigProvider).failClosedStream &&
            _cameraActive &&
            (next == WebSocketConnectionStatus.error ||
                next == WebSocketConnectionStatus.disconnected);
        if (shouldSeal) {
          _sealUplink();
        }
      },
    );

    final wsState = ref.watch(webSocketProvider);
    final liveTelemetry = ref.watch(liveTelemetryStreamProvider).valueOrNull;
    final telemetry = liveTelemetry ?? wsState.telemetry;
    final critical = telemetry.distressScore >= config.alarmThreshold;

    return PremiumMedicalScaffold(
      title: 'CradleAegis AI',
      currentIndex: 0,
      crisisMode: critical,
      onVoiceMockStream: () => unawaited(_toggleBackendMockStream()),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 720;
          final narrow = constraints.maxWidth < 520;
          final cardWidth = compact ? null : (constraints.maxWidth - 24) / 3;

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                bottom: narrow
                    ? 404
                    : compact
                    ? 274
                    : 24,
                child: FaceMeshVisor(
                  landmarks: telemetry.landmarks,
                  boundingBox: telemetry.boundingBox,
                  statusLabel: _statusLabel(wsState),
                  distressScore: telemetry.distressScore,
                  bpm: telemetry.bpm,
                  liveMode: _cameraActive && !wsState.mockMode,
                  signalStatus: telemetry.status,
                  cameraController: _cameraService.controller,
                ),
              ),
              if (_uplinkSevered)
                const Positioned.fill(child: _UplinkSeveredOverlay()),
              Positioned(
                top: 8,
                left: 0,
                right: 0,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    child: critical
                        ? const _CriticalDistressPanel()
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
              if (!compact) ...[
                Positioned(
                  left: 0,
                  bottom: 0,
                  width: cardWidth,
                  child: _DistressHud(score: telemetry.distressScore),
                ),
                Positioned(
                  left: (cardWidth ?? 0) + 12,
                  bottom: 0,
                  width: cardWidth,
                  child: _BpmHud(bpm: telemetry.bpm),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  width: cardWidth,
                  child: _SignalHud(
                    score: telemetry.distressScore,
                    activeAu: telemetry.activeAu,
                    status: wsState.status,
                    mockMode: wsState.mockMode,
                    cameraActive: _cameraActive,
                    cameraBooting: _cameraBooting,
                    cameraError: _cameraError,
                    onLiveCamera: _startLiveCameraPipeline,
                    onMock: _toggleBackendMockStream,
                  ),
                ),
              ] else if (narrow)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _DistressHud(score: telemetry.distressScore),
                      const SizedBox(height: 10),
                      _BpmHud(bpm: telemetry.bpm),
                      const SizedBox(height: 10),
                      _SignalHud(
                        score: telemetry.distressScore,
                        activeAu: telemetry.activeAu,
                        status: wsState.status,
                        mockMode: wsState.mockMode,
                        cameraActive: _cameraActive,
                        cameraBooting: _cameraBooting,
                        cameraError: _cameraError,
                        onLiveCamera: _startLiveCameraPipeline,
                        onMock: _toggleBackendMockStream,
                      ),
                    ],
                  ),
                )
              else
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _DistressHud(score: telemetry.distressScore),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: _BpmHud(bpm: telemetry.bpm)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _SignalHud(
                        score: telemetry.distressScore,
                        activeAu: telemetry.activeAu,
                        status: wsState.status,
                        mockMode: wsState.mockMode,
                        cameraActive: _cameraActive,
                        cameraBooting: _cameraBooting,
                        cameraError: _cameraError,
                        onLiveCamera: _startLiveCameraPipeline,
                        onMock: _toggleBackendMockStream,
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  String _statusLabel(WebSocketStateModel wsState) {
    if (_cameraActive) {
      return 'Camera Stream';
    }
    if (_cameraBooting) {
      return 'Booting Camera';
    }
    return wsState.mockMode ? 'Mock Stream' : 'Live Stream';
  }

  Future<void> _startLiveCameraPipeline() async {
    if (_cameraBooting || _cameraActive) {
      return;
    }

    setState(() {
      _cameraBooting = true;
      _cameraError = null;
      _uplinkSevered = false;
    });

    try {
      final config = ref.read(medicalConfigProvider);
      _cameraService.setTargetFps(config.frameSamplingFps);
      final connected = await ref
          .read(webSocketProvider.notifier)
          .connect(endpoint: 'ws://127.0.0.1:8000/ws/analyze');
      if (!connected) {
        throw StateError('Backend unavailable');
      }
      ref.read(webSocketProvider.notifier).sendConfigUpdate(config);

      await _cameraService.start(
        onFrame: (frame) {
          ref
              .read(webSocketProvider.notifier)
              .sendBase64Frame(frame.base64Jpeg);
        },
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _cameraActive = true;
        _cameraBooting = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      await ref.read(webSocketProvider.notifier).disconnect(startMock: true);
      setState(() {
        _cameraActive = false;
        _cameraBooting = false;
        _cameraError = 'Camera unavailable';
      });
    }
  }

  Future<void> _toggleBackendMockStream() async {
    setState(() {
      _cameraActive = false;
      _cameraBooting = true;
      _cameraError = null;
      _uplinkSevered = false;
    });
    await _cameraService.dispose();
    final config = ref.read(medicalConfigProvider);
    final connected = await ref
        .read(webSocketProvider.notifier)
        .startBackendMockStream(config);
    if (!mounted) {
      return;
    }
    if (!connected) {
      ref.read(webSocketProvider.notifier).startMockTelemetry();
    }
    setState(() {
      _cameraBooting = false;
      _cameraActive = false;
      _cameraError = connected ? null : 'Backend mock unavailable';
    });
  }

  Future<void> _sealUplink() async {
    await _cameraService.dispose();
    if (!mounted) {
      return;
    }
    setState(() {
      _cameraActive = false;
      _cameraBooting = false;
      _uplinkSevered = true;
      _cameraError = 'Uplink severed';
    });
  }

  void _syncCrisisHaptics(int score, MedicalConfig config) {
    final critical = score >= config.alarmThreshold;
    if (critical && _heartbeatTimer == null) {
      _fireHeartbeat();
      _heartbeatTimer = Timer.periodic(
        const Duration(milliseconds: 1180),
        (_) => _fireHeartbeat(),
      );
      return;
    }

    if (!critical && _heartbeatTimer != null) {
      _heartbeatTimer?.cancel();
      _heartbeatTimer = null;
    }
  }

  void _fireHeartbeat() {
    HapticFeedback.heavyImpact();
    Future<void>.delayed(const Duration(milliseconds: 170), () {
      if (mounted && _heartbeatTimer != null) {
        HapticFeedback.heavyImpact();
      }
    });
  }
}

class _UplinkSeveredOverlay extends StatelessWidget {
  const _UplinkSeveredOverlay();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: CradleColors.obsidian.withValues(alpha: 0.72),
            border: Border.all(
              color: CradleColors.distress.withValues(alpha: 0.34),
            ),
          ),
          child: Center(
            child: PremiumGlassCard(
              borderRadius: 24,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_rounded,
                    color: CradleColors.distress,
                    size: 72,
                    shadows: [
                      Shadow(
                        color: CradleColors.distress.withValues(alpha: 0.56),
                        blurRadius: 28,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Uplink Severed',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: CradleColors.platinum,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CriticalDistressPanel extends StatelessWidget {
  const _CriticalDistressPanel();

  @override
  Widget build(BuildContext context) {
    return PremiumGlassCard(
      borderRadius: 999,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: CradleColors.distress.withValues(alpha: 0.18),
              boxShadow: [
                BoxShadow(
                  color: CradleColors.distress.withValues(alpha: 0.60),
                  blurRadius: 28,
                  spreadRadius: -8,
                ),
                BoxShadow(
                  color: CradleColors.amethyst.withValues(alpha: 0.24),
                  blurRadius: 34,
                  spreadRadius: -12,
                ),
              ],
            ),
            child: const SizedBox.square(
              dimension: 34,
              child: Icon(
                Icons.warning_amber_rounded,
                color: CradleColors.amethyst,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'CRITICAL DISTRESS DETECTED',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: CradleColors.platinum,
              shadows: [
                Shadow(
                  color: CradleColors.distress.withValues(alpha: 0.82),
                  blurRadius: 18,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DistressHud extends StatelessWidget {
  const _DistressHud({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final color = _scoreColor(score);

    return RepaintBoundary(
      child: PremiumGlassCard(
        borderRadius: 22,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _HudHeader(
              icon: Icons.monitor_heart_rounded,
              label: 'Clinical Distress',
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _OdometerNumber(value: score, color: color, size: 58),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text(
                    'CDI',
                    style: Theme.of(
                      context,
                    ).textTheme.labelLarge?.copyWith(color: CradleColors.slate),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _MicroBar(value: score / 100, color: color),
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

class _BpmHud extends StatelessWidget {
  const _BpmHud({required this.bpm});

  final int bpm;

  @override
  Widget build(BuildContext context) {
    final color = _bpmColor(bpm);

    return RepaintBoundary(
      child: PremiumGlassCard(
        borderRadius: 22,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const _HudHeader(icon: Icons.favorite_rounded, label: 'rPPG Pulse'),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _OdometerNumber(value: bpm, color: color, size: 48),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'BPM',
                    style: Theme.of(
                      context,
                    ).textTheme.labelLarge?.copyWith(color: CradleColors.slate),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _MicroBar(value: bpm / 180, color: color),
          ],
        ),
      ),
    );
  }

  Color _bpmColor(int value) {
    if (value >= 165 || value == 0) {
      return CradleColors.distress;
    }
    if (value >= 145) {
      return CradleColors.amethyst;
    }
    return CradleColors.emerald;
  }
}

class _SignalHud extends StatelessWidget {
  const _SignalHud({
    required this.score,
    required this.activeAu,
    required this.status,
    required this.mockMode,
    required this.cameraActive,
    required this.cameraBooting,
    required this.cameraError,
    required this.onLiveCamera,
    required this.onMock,
  });

  final int score;
  final List<String> activeAu;
  final WebSocketConnectionStatus status;
  final bool mockMode;
  final bool cameraActive;
  final bool cameraBooting;
  final String? cameraError;
  final VoidCallback onLiveCamera;
  final VoidCallback onMock;

  @override
  Widget build(BuildContext context) {
    final nips = (score * 0.41).round();
    final auLabel = activeAu.isEmpty
        ? 'Baseline'
        : activeAu.map((au) => '$au Active').join('  ');

    return RepaintBoundary(
      child: PremiumGlassCard(
        borderRadius: 22,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Expanded(
                  child: _HudHeader(
                    icon: Icons.hub_rounded,
                    label: 'Neonatal FACS',
                  ),
                ),
                _HudIconButton(
                  tooltip: 'Live camera pipeline',
                  icon: Icons.videocam_rounded,
                  active: cameraActive,
                  busy: cameraBooting,
                  onPressed: cameraActive || cameraBooting
                      ? null
                      : onLiveCamera,
                ),
                const SizedBox(width: 8),
                _HudIconButton(
                  tooltip: 'Mock stream',
                  icon: Icons.science_rounded,
                  active: mockMode && !cameraActive,
                  busy: false,
                  onPressed: cameraBooting
                      ? null
                      : mockMode && !cameraActive
                      ? onLiveCamera
                      : onMock,
                ),
              ],
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                _OdometerNumber(
                  value: nips,
                  color: CradleColors.emerald,
                  size: 34,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    cameraError ?? _statusText(status),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              auLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: score >= 75
                    ? CradleColors.distress
                    : CradleColors.amethyst,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _statusText(WebSocketConnectionStatus status) {
    if (cameraBooting) {
      return 'Camera booting';
    }
    if (cameraActive) {
      return 'Real-time analyze';
    }
    return switch (status) {
      WebSocketConnectionStatus.connecting => 'Connecting',
      WebSocketConnectionStatus.connected => 'Connected',
      WebSocketConnectionStatus.disconnected => 'Disconnected',
      WebSocketConnectionStatus.error => 'Recovered',
    };
  }
}

class _HudHeader extends StatelessWidget {
  const _HudHeader({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: CradleColors.emerald, size: 18),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
      ],
    );
  }
}

class _OdometerNumber extends StatelessWidget {
  const _OdometerNumber({
    required this.value,
    required this.color,
    required this.size,
  });

  final int value;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<int>(
      key: ValueKey(value),
      tween: IntTween(begin: 0, end: value),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutExpo,
      builder: (context, animatedValue, child) {
        return Text(
          animatedValue.toString().padLeft(2, '0'),
          style: CradleTextStyles.telemetry(size: size, color: color).copyWith(
            shadows: [
              Shadow(color: color.withValues(alpha: 0.54), blurRadius: 24),
            ],
          ),
        );
      },
    );
  }
}

class _MicroBar extends StatelessWidget {
  const _MicroBar({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 8,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: CustomPaint(
          painter: _MicroBarPainter(value: value.clamp(0, 1), color: color),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _MicroBarPainter extends CustomPainter {
  const _MicroBarPainter({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final trackPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          CradleColors.platinum.withValues(alpha: 0.05),
          CradleColors.platinum.withValues(alpha: 0.12),
        ],
      ).createShader(rect);
    final activePaint = Paint()
      ..shader = LinearGradient(
        colors: [CradleColors.emerald, color],
      ).createShader(rect);

    canvas
      ..drawRect(rect, trackPaint)
      ..drawRect(
        Rect.fromLTWH(0, 0, size.width * value, size.height),
        activePaint,
      );
  }

  @override
  bool shouldRepaint(covariant _MicroBarPainter oldDelegate) {
    return oldDelegate.value != value || oldDelegate.color != color;
  }
}

class _HudIconButton extends StatelessWidget {
  const _HudIconButton({
    required this.tooltip,
    required this.icon,
    required this.active,
    required this.busy,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final bool active;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final color = active ? CradleColors.emerald : CradleColors.slate;

    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onPressed,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: active ? 0.12 : 0.05),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: CradleColors.emerald.withValues(alpha: 0.34),
                      blurRadius: 20,
                      spreadRadius: -8,
                    ),
                  ]
                : const [],
            border: Border.all(color: color.withValues(alpha: 0.28)),
          ),
          child: SizedBox.square(
            dimension: 36,
            child: busy
                ? Padding(
                    padding: const EdgeInsets.all(9),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: CradleColors.emerald,
                    ),
                  )
                : Icon(icon, color: color, size: 19),
          ),
        ),
      ),
    );
  }
}
