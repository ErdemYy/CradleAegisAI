import 'package:flutter_riverpod/flutter_riverpod.dart';

class MedicalConfig {
  const MedicalConfig({
    required this.microMimicGain,
    required this.alarmThreshold,
    required this.frameSamplingFps,
    required this.encryptedTransport,
    required this.failClosedStream,
  });

  final double microMimicGain;
  final int alarmThreshold;
  final int frameSamplingFps;
  final bool encryptedTransport;
  final bool failClosedStream;

  static const defaults = MedicalConfig(
    microMimicGain: 0.68,
    alarmThreshold: 75,
    frameSamplingFps: 12,
    encryptedTransport: true,
    failClosedStream: true,
  );

  MedicalConfig copyWith({
    double? microMimicGain,
    int? alarmThreshold,
    int? frameSamplingFps,
    bool? encryptedTransport,
    bool? failClosedStream,
  }) {
    return MedicalConfig(
      microMimicGain: microMimicGain ?? this.microMimicGain,
      alarmThreshold: alarmThreshold ?? this.alarmThreshold,
      frameSamplingFps: frameSamplingFps ?? this.frameSamplingFps,
      encryptedTransport: encryptedTransport ?? this.encryptedTransport,
      failClosedStream: failClosedStream ?? this.failClosedStream,
    );
  }

  Map<String, Object> toBackendPayload() {
    return {
      'type': 'config_update',
      'micro_mimic_gain': microMimicGain,
      'alarm_threshold': alarmThreshold,
      'frame_sampling_fps': frameSamplingFps,
      'encrypted_transport': encryptedTransport,
      'fail_closed_stream': failClosedStream,
    };
  }
}

final medicalConfigProvider =
    StateNotifierProvider<MedicalConfigController, MedicalConfig>((ref) {
      return MedicalConfigController();
    });

class MedicalConfigController extends StateNotifier<MedicalConfig> {
  MedicalConfigController() : super(MedicalConfig.defaults);

  void setMicroMimicGain(double value) {
    state = state.copyWith(microMimicGain: value.clamp(0, 2));
  }

  void setAlarmThreshold(double value) {
    state = state.copyWith(alarmThreshold: value.round().clamp(1, 100));
  }

  void setFrameSamplingFps(double value) {
    state = state.copyWith(frameSamplingFps: value.round().clamp(1, 30));
  }

  void setEncryptedTransport(bool value) {
    state = state.copyWith(encryptedTransport: value);
  }

  void setFailClosedStream(bool value) {
    state = state.copyWith(failClosedStream: value);
  }
}
