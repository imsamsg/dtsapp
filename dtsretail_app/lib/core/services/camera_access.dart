import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final cameraAccessProvider = Provider((ref) => const CameraAccess());

/// Reads the camera permission without asking for it, and opens the phone's
/// settings page for this app, the only way back after a permanent refusal.
class CameraAccess {
  const CameraAccess();

  static const _channel = MethodChannel('dtsretail/camera_access');

  Future<bool> isGranted() async => await _channel.invokeMethod<bool>('isGranted') ?? false;

  Future<void> openSettings() => _channel.invokeMethod<void>('openSettings');
}
