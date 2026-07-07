import 'dart:async';
import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

class EncodedCameraFrame {
  const EncodedCameraFrame({
    required this.base64Jpeg,
    required this.width,
    required this.height,
  });

  final String base64Jpeg;
  final int width;
  final int height;
}

class CameraService {
  CameraService({int maxFps = 12}) : _targetFps = maxFps.clamp(1, 30);

  int _targetFps;
  CameraController? _controller;
  bool _encoding = false;
  bool _streaming = false;
  DateTime _lastSentAt = DateTime.fromMillisecondsSinceEpoch(0);

  CameraController? get controller => _controller;
  bool get isStreaming => _streaming;
  int get targetFps => _targetFps;

  void setTargetFps(int fps) {
    _targetFps = fps.clamp(1, 30);
  }

  Future<void> start({
    required ValueChanged<EncodedCameraFrame> onFrame,
  }) async {
    if (_streaming) {
      return;
    }

    final cameras = await availableCameras();
    final frontCamera = cameras.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );

    final controller = CameraController(
      frontCamera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    _controller = controller;
    await controller.initialize();

    _streaming = true;
    await controller.startImageStream((image) {
      _handleFrame(image, onFrame);
    });
  }

  Future<void> stop() async {
    final controller = _controller;
    _streaming = false;
    _encoding = false;

    if (controller == null) {
      return;
    }

    if (controller.value.isStreamingImages) {
      await controller.stopImageStream();
    }
  }

  Future<void> dispose() async {
    final controller = _controller;
    _controller = null;
    _streaming = false;
    _encoding = false;

    if (controller == null) {
      return;
    }

    if (controller.value.isStreamingImages) {
      await controller.stopImageStream();
    }
    await controller.dispose();
  }

  void _handleFrame(
    CameraImage image,
    ValueChanged<EncodedCameraFrame> onFrame,
  ) {
    final minimumGap = Duration(milliseconds: (1000 / _targetFps).round());
    final now = DateTime.now();
    if (_encoding || now.difference(_lastSentAt) < minimumGap) {
      return;
    }

    _encoding = true;
    _lastSentAt = now;

    final payload = _FrameEncodePayload.fromCameraImage(image);
    compute(_encodeCameraImage, payload)
        .then((frame) {
          if (_streaming) {
            onFrame(frame);
          }
        })
        .catchError((_) {})
        .whenComplete(() {
          _encoding = false;
        });
  }
}

class _PlanePayload {
  const _PlanePayload({
    required this.bytes,
    required this.bytesPerRow,
    required this.bytesPerPixel,
  });

  final Uint8List bytes;
  final int bytesPerRow;
  final int bytesPerPixel;
}

class _FrameEncodePayload {
  const _FrameEncodePayload({
    required this.width,
    required this.height,
    required this.formatGroup,
    required this.planes,
  });

  factory _FrameEncodePayload.fromCameraImage(CameraImage image) {
    return _FrameEncodePayload(
      width: image.width,
      height: image.height,
      formatGroup: image.format.group.name,
      planes: [
        for (final plane in image.planes)
          _PlanePayload(
            bytes: Uint8List.fromList(plane.bytes),
            bytesPerRow: plane.bytesPerRow,
            bytesPerPixel: plane.bytesPerPixel ?? 1,
          ),
      ],
    );
  }

  final int width;
  final int height;
  final String formatGroup;
  final List<_PlanePayload> planes;
}

EncodedCameraFrame _encodeCameraImage(_FrameEncodePayload payload) {
  final image = switch (payload.formatGroup) {
    'bgra8888' => _bgra8888ToImage(payload),
    _ => _yuv420ToImage(payload),
  };

  final jpeg = img.encodeJpg(image, quality: 58);
  return EncodedCameraFrame(
    base64Jpeg: base64Encode(jpeg),
    width: payload.width,
    height: payload.height,
  );
}

img.Image _yuv420ToImage(_FrameEncodePayload payload) {
  final yPlane = payload.planes[0];
  final uPlane = payload.planes[1];
  final vPlane = payload.planes[2];
  final output = img.Image(width: payload.width, height: payload.height);

  for (var y = 0; y < payload.height; y += 1) {
    final uvRow = (y >> 1) * uPlane.bytesPerRow;
    final yRow = y * yPlane.bytesPerRow;

    for (var x = 0; x < payload.width; x += 1) {
      final uvIndex = uvRow + ((x >> 1) * uPlane.bytesPerPixel);
      final yp = yPlane.bytes[yRow + x];
      final up = uPlane.bytes[uvIndex] - 128;
      final vp = vPlane.bytes[uvIndex] - 128;

      final r = (yp + (1.402 * vp)).round().clamp(0, 255);
      final g = (yp - (0.344136 * up) - (0.714136 * vp)).round().clamp(0, 255);
      final b = (yp + (1.772 * up)).round().clamp(0, 255);
      output.setPixelRgb(x, y, r, g, b);
    }
  }

  return output;
}

img.Image _bgra8888ToImage(_FrameEncodePayload payload) {
  final plane = payload.planes[0];
  final output = img.Image(width: payload.width, height: payload.height);

  for (var y = 0; y < payload.height; y += 1) {
    final row = y * plane.bytesPerRow;
    for (var x = 0; x < payload.width; x += 1) {
      final index = row + (x * 4);
      final b = plane.bytes[index];
      final g = plane.bytes[index + 1];
      final r = plane.bytes[index + 2];
      output.setPixelRgb(x, y, r, g, b);
    }
  }

  return output;
}
