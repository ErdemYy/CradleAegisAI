import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

enum VoiceCommandType { exportReport, mockStream }

class VoiceCommand {
  const VoiceCommand({
    required this.id,
    required this.type,
    required this.phrase,
    required this.timestamp,
  });

  final int id;
  final VoiceCommandType type;
  final String phrase;
  final DateTime timestamp;
}

class VoiceHudState {
  const VoiceHudState({
    required this.available,
    required this.listening,
    required this.wakeActive,
    required this.transcript,
    required this.soundLevel,
    this.lastCommand,
    this.message,
  });

  final bool available;
  final bool listening;
  final bool wakeActive;
  final String transcript;
  final double soundLevel;
  final VoiceCommand? lastCommand;
  final String? message;

  static const initial = VoiceHudState(
    available: false,
    listening: false,
    wakeActive: false,
    transcript: 'Awaiting Aegis',
    soundLevel: 0,
  );

  VoiceHudState copyWith({
    bool? available,
    bool? listening,
    bool? wakeActive,
    String? transcript,
    double? soundLevel,
    VoiceCommand? lastCommand,
    String? message,
  }) {
    return VoiceHudState(
      available: available ?? this.available,
      listening: listening ?? this.listening,
      wakeActive: wakeActive ?? this.wakeActive,
      transcript: transcript ?? this.transcript,
      soundLevel: soundLevel ?? this.soundLevel,
      lastCommand: lastCommand ?? this.lastCommand,
      message: message ?? this.message,
    );
  }
}

final voiceCommandProvider =
    StateNotifierProvider<VoiceCommandController, VoiceHudState>((ref) {
      final controller = VoiceCommandController();
      unawaited(controller.start());
      return controller;
    });

class VoiceCommandController extends StateNotifier<VoiceHudState> {
  VoiceCommandController() : super(VoiceHudState.initial);

  final SpeechToText _speech = SpeechToText();
  Timer? _restartTimer;
  Timer? _wakeTimer;
  bool _disposed = false;
  bool _starting = false;
  int _commandId = 0;
  DateTime _lastCommandAt = DateTime.fromMillisecondsSinceEpoch(0);
  VoiceCommandType? _lastCommandType;

  Future<void> start() async {
    if (_disposed || _starting || _speech.isListening) {
      return;
    }
    _starting = true;
    try {
      final available = await _speech.initialize(
        onError: _onError,
        onStatus: _onStatus,
        finalTimeout: const Duration(milliseconds: 900),
      );
      if (_disposed) {
        return;
      }
      state = state.copyWith(
        available: available,
        message: available ? 'Sterile voice online' : 'Voice unavailable',
      );
      if (available) {
        await _listen();
      }
    } catch (_) {
      if (!_disposed) {
        state = state.copyWith(
          available: false,
          listening: false,
          message: 'Voice unavailable',
        );
      }
    } finally {
      _starting = false;
    }
  }

  Future<void> _listen() async {
    if (_disposed || !_speech.isAvailable || _speech.isListening) {
      return;
    }
    try {
      await _speech.listen(
        onResult: _onResult,
        onSoundLevelChange: _onSoundLevel,
        listenOptions: SpeechListenOptions(
          partialResults: true,
          listenMode: ListenMode.confirmation,
          cancelOnError: false,
          listenFor: Duration(seconds: 28),
          pauseFor: Duration(seconds: 4),
        ),
      );
      if (!_disposed) {
        state = state.copyWith(listening: true, message: 'Listening');
      }
    } catch (_) {
      _scheduleRestart();
    }
  }

  void _onResult(SpeechRecognitionResult result) {
    final phrase = result.recognizedWords.trim();
    if (phrase.isEmpty || _disposed) {
      return;
    }

    final normalized = phrase.toLowerCase();
    final hasWakeWord = normalized.contains('aegis');
    if (hasWakeWord) {
      _activateWakeWord();
    }

    final commandType = _commandTypeFor(normalized);
    if (commandType != null) {
      _emitCommand(commandType, phrase);
    } else {
      state = state.copyWith(
        transcript: phrase,
        wakeActive: hasWakeWord || state.wakeActive,
      );
    }
  }

  void _onSoundLevel(double level) {
    if (_disposed) {
      return;
    }
    final normalized = ((level + 2) / 14).clamp(0.0, 1.0);
    state = state.copyWith(soundLevel: normalized);
  }

  void _onStatus(String status) {
    if (_disposed) {
      return;
    }
    final listening = status == SpeechToText.listeningStatus;
    state = state.copyWith(listening: listening);
    if (!listening) {
      _scheduleRestart();
    }
  }

  void _onError(SpeechRecognitionError error) {
    if (_disposed) {
      return;
    }
    state = state.copyWith(
      listening: false,
      message: error.errorMsg.isEmpty ? 'Voice retrying' : error.errorMsg,
    );
    _scheduleRestart();
  }

  VoiceCommandType? _commandTypeFor(String phrase) {
    if (phrase.contains('export report')) {
      return VoiceCommandType.exportReport;
    }
    if (phrase.contains('aegis mock stream') ||
        phrase.contains('mock stream') && phrase.contains('aegis')) {
      return VoiceCommandType.mockStream;
    }
    return null;
  }

  void _emitCommand(VoiceCommandType type, String phrase) {
    final now = DateTime.now();
    if (_lastCommandType == type &&
        now.difference(_lastCommandAt) < const Duration(seconds: 2)) {
      return;
    }
    _lastCommandAt = now;
    _lastCommandType = type;
    _commandId += 1;
    _activateWakeWord();
    HapticFeedback.vibrate();
    state = state.copyWith(
      transcript: phrase,
      lastCommand: VoiceCommand(
        id: _commandId,
        type: type,
        phrase: phrase,
        timestamp: now,
      ),
      message: type == VoiceCommandType.exportReport
          ? 'Export command accepted'
          : 'Mock stream command accepted',
    );
  }

  void _activateWakeWord() {
    _wakeTimer?.cancel();
    state = state.copyWith(wakeActive: true);
    _wakeTimer = Timer(const Duration(seconds: 3), () {
      if (!_disposed) {
        state = state.copyWith(wakeActive: false);
      }
    });
  }

  void _scheduleRestart() {
    if (_disposed || !_speech.isAvailable) {
      return;
    }
    _restartTimer?.cancel();
    _restartTimer = Timer(const Duration(milliseconds: 700), () {
      if (!_disposed && !_speech.isListening) {
        unawaited(_listen());
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _restartTimer?.cancel();
    _wakeTimer?.cancel();
    unawaited(_speech.cancel());
    super.dispose();
  }
}
