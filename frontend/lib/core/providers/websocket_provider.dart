import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:cradle_aegis_ai/core/providers/medical_config_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

enum WebSocketConnectionStatus { connecting, connected, disconnected, error }

class ClinicalTelemetry {
  const ClinicalTelemetry({
    required this.distressScore,
    required this.bpm,
    required this.landmarks,
    required this.boundingBox,
    required this.activeAu,
    required this.status,
    this.event,
  });

  final int distressScore;
  final int bpm;
  final List<ClinicalLandmark> landmarks;
  final FaceBoundingBox boundingBox;
  final List<String> activeAu;
  final String status;
  final String? event;

  static const empty = ClinicalTelemetry(
    distressScore: 0,
    bpm: 0,
    landmarks: [],
    boundingBox: FaceBoundingBox.empty,
    activeAu: [],
    status: 'no_face',
  );
}

class ClinicalLandmark {
  const ClinicalLandmark({required this.x, required this.y, required this.z});

  final double x;
  final double y;
  final double z;

  Offset get offset => Offset(x, y);
}

class FaceBoundingBox {
  const FaceBoundingBox({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.centerX,
    required this.centerY,
  });

  final double x;
  final double y;
  final double width;
  final double height;
  final double centerX;
  final double centerY;

  static const empty = FaceBoundingBox(
    x: 0,
    y: 0,
    width: 0,
    height: 0,
    centerX: 0,
    centerY: 0,
  );

  bool get isValid => width > 0 && height > 0;
}

class WebSocketStateModel {
  const WebSocketStateModel({
    required this.status,
    required this.telemetry,
    required this.history,
    required this.sessionSamples,
    this.message,
    this.mockMode = true,
  });

  final WebSocketConnectionStatus status;
  final ClinicalTelemetry telemetry;
  final List<int> history;
  final List<ClinicalSample> sessionSamples;
  final String? message;
  final bool mockMode;

  WebSocketStateModel copyWith({
    WebSocketConnectionStatus? status,
    ClinicalTelemetry? telemetry,
    List<int>? history,
    List<ClinicalSample>? sessionSamples,
    String? message,
    bool? mockMode,
  }) {
    return WebSocketStateModel(
      status: status ?? this.status,
      telemetry: telemetry ?? this.telemetry,
      history: history ?? this.history,
      sessionSamples: sessionSamples ?? this.sessionSamples,
      message: message ?? this.message,
      mockMode: mockMode ?? this.mockMode,
    );
  }
}

class ClinicalSample {
  const ClinicalSample({
    required this.timestamp,
    required this.score,
    this.bpm = 0,
    this.event,
  });

  final DateTime timestamp;
  final int score;
  final int bpm;
  final String? event;
}

final webSocketProvider =
    StateNotifierProvider<WebSocketController, WebSocketStateModel>((ref) {
      return WebSocketController()..startMockTelemetry();
    });

final liveTelemetryStreamProvider = StreamProvider<ClinicalTelemetry>((ref) {
  return ref.watch(webSocketProvider.notifier).telemetryStream;
});

class WebSocketController extends StateNotifier<WebSocketStateModel> {
  WebSocketController()
    : super(
        const WebSocketStateModel(
          status: WebSocketConnectionStatus.disconnected,
          telemetry: ClinicalTelemetry.empty,
          history: [],
          sessionSamples: [],
        ),
      );

  final StreamController<ClinicalTelemetry> _telemetryController =
      StreamController<ClinicalTelemetry>.broadcast();
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _mockTimer;
  bool _backendMockMode = false;
  int _tick = 0;

  Stream<ClinicalTelemetry> get telemetryStream => _telemetryController.stream;

  Future<bool> connect({
    String endpoint = 'ws://127.0.0.1:8000/ws/analyze',
    bool backendMockMode = false,
  }) async {
    _mockTimer?.cancel();
    _backendMockMode = backendMockMode;
    await _subscription?.cancel();
    await _channel?.sink.close();

    state = state.copyWith(
      status: WebSocketConnectionStatus.connecting,
      mockMode: false,
      message: 'Connecting',
    );

    try {
      final channel = WebSocketChannel.connect(Uri.parse(endpoint));
      _channel = channel;
      await channel.ready.timeout(const Duration(seconds: 3));

      state = state.copyWith(
        status: WebSocketConnectionStatus.connected,
        mockMode: false,
        message: 'Connected',
      );

      _subscription = channel.stream.listen(
        _handleBackendMessage,
        onError: (_) => _recoverWithMock('Backend unavailable'),
        onDone: () => _recoverWithMock('Stream closed'),
        cancelOnError: false,
      );
      return true;
    } catch (_) {
      _recoverWithMock('Backend unavailable');
      return false;
    }
  }

  Future<void> disconnect({bool startMock = true}) async {
    _mockTimer?.cancel();
    _backendMockMode = false;
    await _subscription?.cancel();
    await _channel?.sink.close();
    _subscription = null;
    _channel = null;
    if (!mounted) {
      return;
    }
    state = state.copyWith(
      status: WebSocketConnectionStatus.disconnected,
      mockMode: startMock,
      message: 'Disconnected',
    );
    if (startMock) {
      startMockTelemetry();
    }
  }

  void startMockTelemetry() {
    _mockTimer?.cancel();
    _backendMockMode = false;
    state = state.copyWith(
      status: WebSocketConnectionStatus.connecting,
      mockMode: true,
      message: 'Mock telemetry',
    );

    Future<void>.delayed(const Duration(milliseconds: 650), () {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        status: WebSocketConnectionStatus.connected,
        mockMode: true,
        message: 'Mock telemetry',
      );
      _emitLocalMockTelemetry();
      _mockTimer = Timer.periodic(const Duration(milliseconds: 850), (_) {
        _emitLocalMockTelemetry();
      });
    });
  }

  void _emitLocalMockTelemetry() {
    _tick += 1;
    final telemetry = _mockTelemetry(_tick);
    _commitTelemetry(telemetry, mockMode: true);
    _telemetryController.add(telemetry);
  }

  Future<bool> startBackendMockStream(MedicalConfig config) async {
    final connected = await connect(backendMockMode: true);
    if (!connected) {
      return false;
    }
    sendConfigUpdate(config);
    state = state.copyWith(mockMode: true, message: 'Backend synthetic stream');
    final intervalMs = (1000 / config.frameSamplingFps.clamp(1, 30)).round();
    _mockTimer?.cancel();
    _mockTimer = Timer.periodic(Duration(milliseconds: intervalMs), (_) {
      _sendJson({'type': 'mock_frame'});
    });
    return true;
  }

  void applyFrameSampling(int fps) {
    if (!_backendMockMode || _mockTimer == null) {
      return;
    }
    final intervalMs = (1000 / fps.clamp(1, 30)).round();
    _mockTimer?.cancel();
    _mockTimer = Timer.periodic(Duration(milliseconds: intervalMs), (_) {
      _sendJson({'type': 'mock_frame'});
    });
  }

  void sendFrame(Uint8List jpegBytes) {
    try {
      if (state.status == WebSocketConnectionStatus.connected &&
          !state.mockMode) {
        _channel?.sink.add(jpegBytes);
      }
    } catch (_) {
      _recoverWithMock('Frame rejected');
    }
  }

  void sendBase64Frame(String jpegBase64) {
    try {
      if (state.status == WebSocketConnectionStatus.connected &&
          !state.mockMode) {
        _channel?.sink.add(jpegBase64);
      }
    } catch (_) {
      _recoverWithMock('Frame rejected');
    }
  }

  void sendConfigUpdate(MedicalConfig config) {
    _sendJson(config.toBackendPayload());
    applyFrameSampling(config.frameSamplingFps);
  }

  void _sendJson(Map<String, Object> payload) {
    try {
      if (state.status == WebSocketConnectionStatus.connected) {
        _channel?.sink.add(jsonEncode(payload));
      }
    } catch (_) {
      _recoverWithMock('Control message rejected');
    }
  }

  void _handleBackendMessage(dynamic data) {
    try {
      final payload = jsonDecode(data as String) as Map<String, dynamic>;
      final score = (payload['distress_score'] as num?)?.round() ?? 0;
      final telemetry = ClinicalTelemetry(
        distressScore: score.clamp(0, 100),
        bpm: ((payload['bpm'] as num?)?.round() ?? 0).clamp(0, 240),
        landmarks: _parseLandmarks(payload['landmarks']),
        boundingBox: _parseBoundingBox(payload['bounding_box']),
        activeAu: _parseActiveAu(payload['active_au']),
        status: (payload['status'] as String?) ?? 'ok',
        event: _parseEvent(payload['event']),
      );
      _commitTelemetry(
        telemetry,
        status: WebSocketConnectionStatus.connected,
        mockMode: _backendMockMode,
        message: _backendMockMode ? 'Backend synthetic stream' : 'Connected',
      );
      _telemetryController.add(telemetry);
    } catch (_) {
      state = state.copyWith(
        status: WebSocketConnectionStatus.error,
        message: 'Telemetry parse error',
      );
    }
  }

  void _recoverWithMock(String reason) {
    _backendMockMode = false;
    state = state.copyWith(
      status: WebSocketConnectionStatus.error,
      message: reason,
      mockMode: true,
    );
    startMockTelemetry();
  }

  ClinicalTelemetry _mockTelemetry(int tick) {
    final phase = tick / 4.0;
    final score = (34 + (sin(phase) * 18) + (sin(phase * 0.47) * 11)).round();
    final boundedScore = score.clamp(8, 86);
    final activeAu = <String>[
      if (boundedScore > 42) 'AU4',
      if (boundedScore > 50) 'AU6',
      if (boundedScore > 58) 'AU9/AU25',
    ];

    return ClinicalTelemetry(
      distressScore: boundedScore,
      bpm: (132 + (sin(phase * 1.2) * 12)).round().clamp(90, 180),
      landmarks: _mockLandmarks(phase),
      boundingBox: const FaceBoundingBox(
        x: 0.30,
        y: 0.20,
        width: 0.40,
        height: 0.58,
        centerX: 0.50,
        centerY: 0.49,
      ),
      activeAu: activeAu,
      event: tick % 41 == 0
          ? 'Deep Spasm'
          : tick % 79 == 0
          ? 'Crying Crisis'
          : null,
      status: 'ok',
    );
  }

  List<ClinicalLandmark> _mockLandmarks(double phase) {
    final points = <ClinicalLandmark>[];
    const center = Offset(0.5, 0.5);

    for (var i = 0; i < 150; i += 1) {
      final angle = (i / 150) * pi * 2;
      final pulse = sin(phase + angle * 1.7) * 0.012;
      points.add(
        _landmark(
          center.dx + cos(angle) * (0.205 + pulse),
          center.dy + sin(angle) * (0.285 + pulse),
          sin(angle) * 0.08,
        ),
      );
    }

    for (var i = 0; i < 48; i += 1) {
      final angle = (i / 48) * pi * 2;
      points.add(
        _landmark(0.405 + cos(angle) * 0.055, 0.42 + sin(angle) * 0.028, 0.06),
      );
      points.add(
        _landmark(0.595 + cos(angle) * 0.055, 0.42 + sin(angle) * 0.028, 0.06),
      );
    }

    for (var i = 0; i < 56; i += 1) {
      final angle = (i / 56) * pi * 2;
      final mouthOpen = 0.022 + (sin(phase) + 1) * 0.012;
      points.add(
        _landmark(
          0.5 + cos(angle) * 0.09,
          0.66 + sin(angle) * (0.024 + mouthOpen),
          0.08,
        ),
      );
    }

    while (points.length < 478) {
      final index = points.length;
      final angle = (index / 478) * pi * 2 * 7;
      final band = (index % 176) / 175;
      final y = 0.22 + (band * 0.56);
      final width = 0.19 * sqrt(max(0.05, 1 - pow((band * 2) - 1, 2)));
      points.add(
        _landmark(
          center.dx + cos(angle) * width,
          y + sin(angle + phase) * 0.006,
          cos(angle) * 0.07,
        ),
      );
    }

    return points;
  }

  ClinicalLandmark _landmark(double x, double y, double z) {
    return ClinicalLandmark(x: x.clamp(0, 1), y: y.clamp(0, 1), z: z);
  }

  List<int> _appendHistory(int score) {
    final next = [...state.history, score];
    if (next.length <= 48) {
      return next;
    }
    return next.sublist(next.length - 48);
  }

  List<ClinicalSample> _appendSessionSample(ClinicalTelemetry telemetry) {
    final now = DateTime.now();
    final cutoff = now.subtract(const Duration(minutes: 5));
    return [
      for (final sample in state.sessionSamples)
        if (!sample.timestamp.isBefore(cutoff)) sample,
      ClinicalSample(
        timestamp: now,
        score: telemetry.distressScore,
        bpm: telemetry.bpm,
        event: telemetry.event,
      ),
    ];
  }

  void _commitTelemetry(
    ClinicalTelemetry telemetry, {
    WebSocketConnectionStatus? status,
    bool? mockMode,
    String? message,
  }) {
    state = state.copyWith(
      status: status,
      telemetry: telemetry,
      history: _appendHistory(telemetry.distressScore),
      sessionSamples: _appendSessionSample(telemetry),
      mockMode: mockMode,
      message: message,
    );
  }

  List<ClinicalLandmark> _parseLandmarks(Object? rawLandmarks) {
    if (rawLandmarks is! List) {
      return const [];
    }

    return rawLandmarks
        .whereType<Map>()
        .map((point) {
          final x = (point['x'] as num?)?.toDouble() ?? 0;
          final y = (point['y'] as num?)?.toDouble() ?? 0;
          final z = (point['z'] as num?)?.toDouble() ?? 0;
          return ClinicalLandmark(x: x.clamp(0, 1), y: y.clamp(0, 1), z: z);
        })
        .toList(growable: false);
  }

  FaceBoundingBox _parseBoundingBox(Object? rawBoundingBox) {
    if (rawBoundingBox is! Map) {
      return FaceBoundingBox.empty;
    }

    final x = (rawBoundingBox['x'] as num?)?.toDouble() ?? 0;
    final y = (rawBoundingBox['y'] as num?)?.toDouble() ?? 0;
    final width = (rawBoundingBox['width'] as num?)?.toDouble() ?? 0;
    final height = (rawBoundingBox['height'] as num?)?.toDouble() ?? 0;
    final centerX = (rawBoundingBox['center_x'] as num?)?.toDouble() ?? 0;
    final centerY = (rawBoundingBox['center_y'] as num?)?.toDouble() ?? 0;

    return FaceBoundingBox(
      x: x.clamp(0, 1),
      y: y.clamp(0, 1),
      width: width.clamp(0, 1),
      height: height.clamp(0, 1),
      centerX: centerX.clamp(0, 1),
      centerY: centerY.clamp(0, 1),
    );
  }

  List<String> _parseActiveAu(Object? rawActiveAu) {
    if (rawActiveAu is! List) {
      return const [];
    }
    return rawActiveAu.map((value) => value.toString()).toList(growable: false);
  }

  String? _parseEvent(Object? rawEvent) {
    if (rawEvent == null) {
      return null;
    }
    final event = rawEvent.toString().trim();
    return event.isEmpty ? null : event;
  }

  @override
  void dispose() {
    _mockTimer?.cancel();
    _backendMockMode = false;
    _subscription?.cancel();
    _channel?.sink.close();
    _telemetryController.close();
    super.dispose();
  }
}
