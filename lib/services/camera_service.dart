import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CameraFailure implements Exception {
  const CameraFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One opened camera. Must be closed by its owner.
abstract interface class CameraSession {
  Widget buildPreview();
  Future<void> setFlash(bool enabled);

  /// Takes a still picture and returns the image file path.
  Future<String> capture();
  Future<void> close();
}

abstract interface class CameraService {
  Future<CameraSession> open();
}

class PluginCameraService implements CameraService {
  const PluginCameraService();

  @override
  Future<CameraSession> open() async {
    CameraController? controller;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw const CameraFailure('No camera was found on this device.');
      }
      final camera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      controller = CameraController(
        camera,
        ResolutionPreset.max,
        enableAudio: false,
      );
      await controller.initialize();
      await controller.setFlashMode(FlashMode.off).catchError((Object _) {
        // Devices without a flash unit may reject this; preview still works.
      });
      return _PluginCameraSession(controller);
    } on CameraException catch (e) {
      await controller?.dispose();
      throw CameraFailure(e.description ?? 'Camera error (${e.code}).');
    } catch (_) {
      await controller?.dispose();
      rethrow;
    }
  }
}

class _PluginCameraSession implements CameraSession {
  _PluginCameraSession(this._controller);

  final CameraController _controller;

  @override
  Widget buildPreview() => CameraPreview(_controller);

  @override
  Future<void> setFlash(bool enabled) => _guard(
    () => _controller.setFlashMode(enabled ? FlashMode.always : FlashMode.off),
  );

  @override
  Future<String> capture() =>
      _guard(() async => (await _controller.takePicture()).path);

  @override
  Future<void> close() => _controller.dispose();

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on CameraException catch (e) {
      throw CameraFailure(e.description ?? 'Camera error (${e.code}).');
    }
  }
}

final cameraServiceProvider = Provider<CameraService>(
  (ref) => const PluginCameraService(),
);
