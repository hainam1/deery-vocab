import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';

/// Which way a phone camera looks.
enum CameraFacing { back, front }

class WebCameraDevice {
  const WebCameraDevice({required this.deviceId, required this.label});

  final String deviceId;
  final String label;

  @override
  bool operator ==(Object other) =>
      other is WebCameraDevice && other.deviceId == deviceId;

  @override
  int get hashCode => deviceId.hashCode;
}

class CameraCaptureException implements Exception {
  const CameraCaptureException(this.code, [this.description]);

  final String code;
  final String? description;

  @override
  String toString() => description == null ? code : '$code: $description';
}

abstract interface class CameraCaptureSession {
  /// Changes when a phone is turned while the camera is open.
  ValueListenable<double> get aspectRatio;

  List<WebCameraDevice> get devices;

  WebCameraDevice? get selectedDevice;

  /// Null when the browser does not say, as with most computer webcams.
  CameraFacing? get facing;

  /// Opens [deviceId] when given, otherwise the best camera looking [facing].
  Future<void> initialize({
    String? deviceId,
    CameraFacing facing = CameraFacing.back,
  });

  Widget buildPreview();

  Future<XFile> takePicture();

  Future<void> dispose();
}

typedef CameraCaptureSessionFactory = CameraCaptureSession Function();
