import 'dart:math';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:cradle_aegis_ai/core/providers/websocket_provider.dart';
import 'package:cradle_aegis_ai/core/theme/app_colors.dart';
import 'package:cradle_aegis_ai/core/widgets/medical_glass_card.dart';
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;

class FaceMeshVisor extends StatefulWidget {
  const FaceMeshVisor({
    required this.landmarks,
    required this.boundingBox,
    required this.statusLabel,
    required this.distressScore,
    required this.bpm,
    required this.liveMode,
    required this.signalStatus,
    this.cameraController,
    super.key,
  });

  final List<ClinicalLandmark> landmarks;
  final FaceBoundingBox boundingBox;
  final String statusLabel;
  final int distressScore;
  final int bpm;
  final bool liveMode;
  final String signalStatus;
  final CameraController? cameraController;

  @override
  State<FaceMeshVisor> createState() => _FaceMeshVisorState();
}

class _FaceMeshVisorState extends State<FaceMeshVisor>
    with TickerProviderStateMixin {
  late final AnimationController _idleController;
  late final AnimationController _scannerController;
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _idleController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
    _scannerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
    _pulseController = AnimationController(
      vsync: this,
      duration: _pulseDuration(widget.bpm),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant FaceMeshVisor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bpm != widget.bpm) {
      _pulseController.duration = _pulseDuration(widget.bpm);
      _pulseController
        ..reset()
        ..repeat();
    }
  }

  @override
  void dispose() {
    _idleController.dispose();
    _scannerController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: Listenable.merge([
                _idleController,
                _scannerController,
              ]),
              builder: (context, child) {
                final idle = sin(_idleController.value * pi * 2) * 0.24;
                final scan = _scannerController.value;
                final hasLiveMesh =
                    widget.liveMode &&
                    widget.landmarks.length >= 32 &&
                    widget.boundingBox.isValid;

                return Stack(
                  children: [
                    Positioned.fill(
                      child: _CameraPreviewLayer(
                        controller: widget.cameraController,
                      ),
                    ),
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: _pulseController,
                        builder: (context, child) {
                          return CustomPaint(
                            painter: _BpmAuraPainter(
                              phase: _pulseController.value,
                              bpm: widget.bpm,
                              distressScore: widget.distressScore,
                            ),
                          );
                        },
                      ),
                    ),
                    Positioned.fill(
                      child: ShaderMask(
                        blendMode: BlendMode.srcATop,
                        shaderCallback: (bounds) {
                          final travel = -1.45 + (scan * 2.9);
                          return LinearGradient(
                            begin: Alignment(0, travel - 0.25),
                            end: Alignment(0, travel + 0.25),
                            colors: [
                              CradleColors.emerald.withValues(alpha: 0),
                              CradleColors.platinum.withValues(alpha: 0.30),
                              CradleColors.emerald.withValues(alpha: 0.78),
                              CradleColors.platinum.withValues(alpha: 0.52),
                              CradleColors.emerald.withValues(alpha: 0),
                            ],
                            stops: const [0, 0.38, 0.50, 0.58, 1],
                          ).createShader(bounds);
                        },
                        child: RepaintBoundary(
                          child: CustomPaint(
                            isComplex: true,
                            willChange: true,
                            painter: hasLiveMesh
                                ? _LiveFaceMeshPainter(
                                    landmarks: widget.landmarks,
                                    boundingBox: widget.boundingBox,
                                    distressScore: widget.distressScore,
                                    scannerPhase: scan,
                                  )
                                : _HolographicFacePainter(
                                    rotationY: idle,
                                    scannerPhase: scan,
                                    distressScore: widget.distressScore,
                                  ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          Positioned(
            top: 18,
            left: 18,
            child: _SignalBadge(label: widget.statusLabel),
          ),
          Positioned(
            right: 18,
            top: 18,
            child: _MeshBadge(label: _landmarkLabel, signal: _hasSignal),
          ),
        ],
      ),
    );
  }

  bool get _hasSignal {
    return widget.signalStatus == 'ok' && widget.landmarks.isNotEmpty;
  }

  String get _landmarkLabel {
    if (!_hasSignal) {
      return '0 NO SIGNAL';
    }
    if (widget.liveMode) {
      return '${widget.landmarks.length} LIVE';
    }
    return '${widget.landmarks.length.clamp(0, 478)} SYNTH';
  }

  Duration _pulseDuration(int bpm) {
    if (bpm <= 0) {
      return const Duration(milliseconds: 900);
    }
    return Duration(milliseconds: (60000 / bpm.clamp(45, 180)).round());
  }
}

class _BpmAuraPainter extends CustomPainter {
  const _BpmAuraPainter({
    required this.phase,
    required this.bpm,
    required this.distressScore,
  });

  final double phase;
  final int bpm;
  final int distressScore;

  @override
  void paint(Canvas canvas, Size size) {
    if (bpm <= 0) {
      return;
    }

    final rect = Offset.zero & size;
    final beat = pow(sin(phase * pi), 6).toDouble();
    final criticalBias = (distressScore / 100).clamp(0.0, 1.0);
    final center = Alignment(0, -0.02).withinRect(rect);
    final radius = min(size.width, size.height) * (0.26 + beat * 0.09);
    final alpha = 0.035 + (beat * 0.10) + (criticalBias * 0.035);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          CradleColors.distress.withValues(alpha: alpha),
          CradleColors.distress.withValues(alpha: alpha * 0.32),
          const Color(0x00000000),
        ],
        stops: const [0, 0.46, 1],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _BpmAuraPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.bpm != bpm ||
        oldDelegate.distressScore != distressScore;
  }
}

class _CameraPreviewLayer extends StatelessWidget {
  const _CameraPreviewLayer({required this.controller});

  final CameraController? controller;

  @override
  Widget build(BuildContext context) {
    final cameraController = controller;
    if (cameraController == null || !cameraController.value.isInitialized) {
      return CustomPaint(painter: _PreviewStandbyPainter());
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: CradleColors.obsidian.withValues(alpha: 0.32),
        ),
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: cameraController.value.previewSize?.height ?? 480,
            height: cameraController.value.previewSize?.width ?? 640,
            child: CameraPreview(cameraController),
          ),
        ),
      ),
    );
  }
}

class _PreviewStandbyPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.1),
          radius: 0.72,
          colors: [
            CradleColors.emerald.withValues(alpha: 0.10),
            CradleColors.obsidian.withValues(alpha: 0.18),
            const Color(0x00000000),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LiveFaceMeshPainter extends CustomPainter {
  const _LiveFaceMeshPainter({
    required this.landmarks,
    required this.boundingBox,
    required this.distressScore,
    required this.scannerPhase,
  });

  final List<ClinicalLandmark> landmarks;
  final FaceBoundingBox boundingBox;
  final int distressScore;
  final double scannerPhase;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final color = _scoreColor(distressScore);
    final points = [
      for (final landmark in landmarks)
        Offset(landmark.x * size.width, landmark.y * size.height),
    ];

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.58
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.40);
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.075)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    final nodePaint = Paint()
      ..style = PaintingStyle.fill
      ..color = CradleColors.platinum.withValues(alpha: 0.82)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);

    final path = Path();
    for (var index = 0; index < points.length; index += 1) {
      _tryConnect(path, points, index, index + 1);
      _tryConnect(path, points, index, index + 7);
      _tryConnect(path, points, index, index + 17);
    }

    canvas
      ..drawPath(path, glowPaint)
      ..drawPath(path, linePaint);

    for (var index = 0; index < points.length; index += 5) {
      final zPulse = (1 - landmarks[index].z.abs()).clamp(0.35, 1.0);
      canvas.drawCircle(points[index], 0.82 * zPulse, nodePaint);
    }

    final bboxRect = Rect.fromLTWH(
      boundingBox.x * size.width,
      boundingBox.y * size.height,
      boundingBox.width * size.width,
      boundingBox.height * size.height,
    );
    final bboxPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..shader = LinearGradient(
        colors: [
          CradleColors.platinum.withValues(alpha: 0.24),
          color.withValues(alpha: 0.50),
          const Color(0x0000BFA5),
        ],
      ).createShader(bboxRect.inflate(12));
    canvas.drawRRect(
      RRect.fromRectAndRadius(bboxRect.inflate(10), const Radius.circular(20)),
      bboxPaint,
    );

    final scannerY = lerpDouble(bboxRect.top, bboxRect.bottom, scannerPhase)!;
    final scannerRect = Rect.fromLTWH(
      bboxRect.left - 18,
      scannerY - 8,
      bboxRect.width + 36,
      16,
    );
    final scannerPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          CradleColors.emerald.withValues(alpha: 0),
          CradleColors.platinum.withValues(alpha: 0.40),
          color.withValues(alpha: 0.50),
          CradleColors.emerald.withValues(alpha: 0),
        ],
      ).createShader(scannerRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(scannerRect, const Radius.circular(16)),
      scannerPaint,
    );

    final vignette = Paint()
      ..shader = RadialGradient(
        radius: 0.78,
        colors: [
          const Color(0x00000000),
          CradleColors.obsidian.withValues(alpha: 0.32),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, vignette);
  }

  void _tryConnect(Path path, List<Offset> points, int start, int end) {
    if (end >= points.length) {
      return;
    }
    final distance = (points[start] - points[end]).distance;
    if (distance > 92) {
      return;
    }
    path
      ..moveTo(points[start].dx, points[start].dy)
      ..lineTo(points[end].dx, points[end].dy);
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

  @override
  bool shouldRepaint(covariant _LiveFaceMeshPainter oldDelegate) {
    return oldDelegate.landmarks != landmarks ||
        oldDelegate.boundingBox != boundingBox ||
        oldDelegate.distressScore != distressScore ||
        oldDelegate.scannerPhase != scannerPhase;
  }
}

class _SignalBadge extends StatelessWidget {
  const _SignalBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return PremiumGlassCard(
      borderRadius: 999,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: CradleColors.emerald,
              boxShadow: [
                BoxShadow(
                  color: CradleColors.emerald.withValues(alpha: 0.70),
                  blurRadius: 12,
                ),
              ],
            ),
            child: const SizedBox.square(dimension: 8),
          ),
          const SizedBox(width: 8),
          Text(label, style: Theme.of(context).textTheme.labelLarge),
        ],
      ),
    );
  }
}

class _MeshBadge extends StatelessWidget {
  const _MeshBadge({required this.label, required this.signal});

  final String label;
  final bool signal;

  @override
  Widget build(BuildContext context) {
    return PremiumGlassCard(
      borderRadius: 999,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: signal ? CradleColors.emerald : CradleColors.distress,
        ),
      ),
    );
  }
}

class _HolographicFacePainter extends CustomPainter {
  const _HolographicFacePainter({
    required this.rotationY,
    required this.scannerPhase,
    required this.distressScore,
  });

  final double rotationY;
  final double scannerPhase;
  final int distressScore;

  static const int _ringCount = 15;
  static const int _segments = 31;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = size.center(Offset.zero);
    final scale = min(size.width, size.height) * 0.35;
    final distressMix = (distressScore / 100).clamp(0.0, 1.0);
    final coreColor = Color.lerp(
      CradleColors.emerald,
      CradleColors.distress,
      max(0, distressMix - 0.42) / 0.58,
    )!;
    final secondaryColor = Color.lerp(
      CradleColors.platinum,
      CradleColors.amethyst,
      distressMix,
    )!;

    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.001)
      ..rotateY(rotationY)
      ..rotateX(-0.08)
      ..rotateZ(sin(scannerPhase * pi * 2) * 0.01);

    final rings = _buildProjectedFace(matrix, center, scale);
    final meshPath = Path();
    final facetPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = secondaryColor.withValues(alpha: 0.035);

    for (var ring = 0; ring < rings.length; ring += 1) {
      final row = rings[ring];
      for (var segment = 0; segment < row.length - 1; segment += 1) {
        meshPath
          ..moveTo(row[segment].dx, row[segment].dy)
          ..lineTo(row[segment + 1].dx, row[segment + 1].dy);

        if (ring < rings.length - 1) {
          final next = rings[ring + 1];
          meshPath
            ..moveTo(row[segment].dx, row[segment].dy)
            ..lineTo(next[segment].dx, next[segment].dy);
          if ((ring + segment) % 4 == 0 && segment < row.length - 2) {
            final facet = Path()
              ..moveTo(row[segment].dx, row[segment].dy)
              ..lineTo(next[segment].dx, next[segment].dy)
              ..lineTo(next[segment + 1].dx, next[segment + 1].dy)
              ..close();
            canvas.drawPath(facet, facetPaint);
          }
          if (segment.isEven && ring.isEven) {
            meshPath
              ..moveTo(row[segment].dx, row[segment].dy)
              ..lineTo(next[segment + 1].dx, next[segment + 1].dy);
          }
        }
      }
    }

    final auraPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = coreColor.withValues(alpha: 0.070)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    final wirePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.62
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          CradleColors.platinum.withValues(alpha: 0.34),
          secondaryColor.withValues(alpha: 0.30),
          coreColor.withValues(alpha: 0.42),
        ],
      ).createShader(rect);

    canvas
      ..drawPath(meshPath, auraPaint)
      ..drawPath(meshPath, wirePaint);

    _drawFeatures(canvas, matrix, center, scale, coreColor, secondaryColor);
    _drawScannerPlane(canvas, size, scannerPhase);
  }

  List<List<Offset>> _buildProjectedFace(
    Matrix4 matrix,
    Offset center,
    double scale,
  ) {
    final rings = <List<Offset>>[];
    for (var ring = 0; ring < _ringCount; ring += 1) {
      final v = ring / (_ringCount - 1);
      final y = -1.13 + (v * 2.18);
      final cranialBias = y < -0.15 ? 1.12 : 1.0 - (max(0, y - 0.15) * 0.28);
      final width = sqrt(max(0.04, 1 - pow(y * 0.82, 2))) * 0.72 * cranialBias;
      final depth = 0.58 + ((1 - v) * 0.10);
      final row = <Offset>[];

      for (var segment = 0; segment < _segments; segment += 1) {
        final s = segment / (_segments - 1);
        final theta = -pi * 0.78 + (s * pi * 1.56);
        final cheekLift = cos(theta).abs() * 0.035 * sin(v * pi);
        final x = sin(theta) * width;
        final z = cos(theta) * depth - cheekLift;
        row.add(_project(matrix, Vector3(x, y, z), center, scale));
      }
      rings.add(row);
    }
    return rings;
  }

  void _drawFeatures(
    Canvas canvas,
    Matrix4 matrix,
    Offset center,
    double scale,
    Color coreColor,
    Color secondaryColor,
  ) {
    final featureGlow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = CradleColors.emerald.withValues(alpha: 0.075)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    final featurePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.95
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader =
          LinearGradient(
            colors: [
              CradleColors.platinum.withValues(alpha: 0.46),
              coreColor.withValues(alpha: 0.58),
              secondaryColor.withValues(alpha: 0.34),
            ],
          ).createShader(
            Rect.fromCenter(
              center: center,
              width: scale * 2,
              height: scale * 2,
            ),
          );

    final leftEye = _ellipse3D(
      matrix,
      center,
      scale,
      Vector3(-0.34, -0.30, 0.61),
      0.16,
      0.055,
    );
    final rightEye = _ellipse3D(
      matrix,
      center,
      scale,
      Vector3(0.34, -0.30, 0.61),
      0.16,
      0.055,
    );
    final mouth = _ellipse3D(
      matrix,
      center,
      scale,
      Vector3(0, 0.48, 0.66),
      0.28,
      0.072,
    );
    final nose = [
      Vector3(0, -0.18, 0.72),
      Vector3(-0.07, 0.02, 0.78),
      Vector3(0, 0.20, 0.82),
      Vector3(0.07, 0.02, 0.78),
      Vector3(0, -0.18, 0.72),
    ].map((point) => _project(matrix, point, center, scale)).toList();
    final brow = [
      Vector3(-0.54, -0.48, 0.58),
      Vector3(-0.27, -0.53, 0.66),
      Vector3(0, -0.49, 0.72),
      Vector3(0.27, -0.53, 0.66),
      Vector3(0.54, -0.48, 0.58),
    ].map((point) => _project(matrix, point, center, scale)).toList();

    for (final path in [
      _pathFrom(leftEye, close: true),
      _pathFrom(rightEye, close: true),
      _pathFrom(mouth, close: true),
      _pathFrom(nose),
      _pathFrom(brow),
    ]) {
      canvas
        ..drawPath(path, featureGlow)
        ..drawPath(path, featurePaint);
    }
  }

  List<Offset> _ellipse3D(
    Matrix4 matrix,
    Offset center,
    double scale,
    Vector3 origin,
    double radiusX,
    double radiusY,
  ) {
    return List.generate(24, (index) {
      final angle = (index / 24) * pi * 2;
      return _project(
        matrix,
        Vector3(
          origin.x + (cos(angle) * radiusX),
          origin.y + (sin(angle) * radiusY),
          origin.z,
        ),
        center,
        scale,
      );
    });
  }

  Path _pathFrom(List<Offset> points, {bool close = false}) {
    final path = Path();
    for (var index = 0; index < points.length; index += 1) {
      if (index == 0) {
        path.moveTo(points[index].dx, points[index].dy);
      } else {
        path.lineTo(points[index].dx, points[index].dy);
      }
    }
    if (close) {
      path.close();
    }
    return path;
  }

  Offset _project(Matrix4 matrix, Vector3 point, Offset center, double scale) {
    final transformed = matrix.transform3(Vector3(point.x, point.y, point.z));
    final perspective = 1 / (1 - (transformed.z * 0.18));
    return Offset(
      center.dx + (transformed.x * scale * perspective),
      center.dy + (transformed.y * scale * perspective),
    );
  }

  void _drawScannerPlane(Canvas canvas, Size size, double phase) {
    final y = lerpDouble(size.height * 0.12, size.height * 0.88, phase)!;
    final rect = Rect.fromLTWH(
      size.width * 0.18,
      y - 18,
      size.width * 0.64,
      36,
    );
    final paint = Paint()
      ..shader = LinearGradient(
        colors: [
          CradleColors.emerald.withValues(alpha: 0),
          CradleColors.platinum.withValues(alpha: 0.38),
          CradleColors.emerald.withValues(alpha: 0.62),
          CradleColors.emerald.withValues(alpha: 0),
        ],
      ).createShader(rect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(18)),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _HolographicFacePainter oldDelegate) {
    return oldDelegate.rotationY != rotationY ||
        oldDelegate.scannerPhase != scannerPhase ||
        oldDelegate.distressScore != distressScore;
  }
}
