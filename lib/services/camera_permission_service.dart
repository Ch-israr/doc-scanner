import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

enum CameraAccess { granted, denied, permanentlyDenied, restricted }

abstract interface class CameraPermissionService {
  /// Reads the current state without showing a system prompt.
  Future<CameraAccess> check();

  /// Shows the system prompt if the platform still allows it.
  Future<CameraAccess> request();

  Future<bool> openSettings();
}

class PluginCameraPermissionService implements CameraPermissionService {
  const PluginCameraPermissionService();

  @override
  Future<CameraAccess> check() async => _map(await Permission.camera.status);

  @override
  Future<CameraAccess> request() async =>
      _map(await Permission.camera.request());

  @override
  Future<bool> openSettings() => openAppSettings();

  CameraAccess _map(PermissionStatus status) {
    if (status.isGranted) return CameraAccess.granted;
    if (status.isPermanentlyDenied) return CameraAccess.permanentlyDenied;
    if (status.isRestricted) return CameraAccess.restricted;
    return CameraAccess.denied;
  }
}

final cameraPermissionProvider = Provider<CameraPermissionService>(
  (ref) => const PluginCameraPermissionService(),
);
