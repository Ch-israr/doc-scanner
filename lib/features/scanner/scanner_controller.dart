import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/camera_permission_service.dart';
import '../../services/camera_service.dart';
import 'scanner_state.dart';

/// Owns the camera lifecycle for the scanner screen.
///
/// Every camera operation runs through one queue, so a quick background and
/// foreground switch can never open two cameras or close one mid-capture.
class ScannerController extends Notifier<ScannerState> {
  Future<void> _queue = Future.value();
  CameraSession? _session;
  late CameraService _camera;
  late CameraPermissionService _permissions;
  bool _active = true;
  bool _disposed = false;
  bool _hasRequested = false;

  @override
  ScannerState build() {
    _camera = ref.watch(cameraServiceProvider);
    _permissions = ref.watch(cameraPermissionProvider);
    _active = true;
    _disposed = false;
    _hasRequested = false;
    ref.onDispose(() {
      _disposed = true;
      unawaited(_enqueue(_close));
    });
    return const ScannerState();
  }

  Future<void> start() => _enqueue(_open);

  /// User-initiated retry: may show the permission prompt again.
  Future<void> retry() {
    _hasRequested = false;
    return _enqueue(_open);
  }

  Future<void> pause() {
    _active = false;
    return _enqueue(() async {
      if (_session == null) return;
      await _close();
      _emit(const ScannerState(status: ScannerStatus.paused));
    });
  }

  Future<void> resume() {
    _active = true;
    return _enqueue(_open);
  }

  Future<bool> openSettings() => _permissions.openSettings();

  Future<void> toggleFlash() => _enqueue(() async {
    final session = _session;
    if (session == null || _disposed) return;
    final target = !state.flashOn;
    try {
      await session.setFlash(target);
      _emit(state.copyWith(flashOn: target));
    } on CameraFailure catch (e) {
      _emit(state.copyWith(message: e.message));
    }
  });

  /// Returns the captured image path, or null if nothing was captured.
  Future<String?> capture() async {
    if (_disposed || state.status != ScannerStatus.ready || state.capturing) {
      return null;
    }
    state = state.copyWith(capturing: true);
    String? path;
    await _enqueue(() async {
      final session = _session;
      if (session == null || _disposed) return;
      try {
        path = await session.capture();
        _emit(state.copyWith(capturing: false));
      } on CameraFailure catch (e) {
        _emit(state.copyWith(capturing: false, message: e.message));
      }
    });
    return path;
  }

  Future<void> _open() async {
    if (_disposed || !_active || _session != null) return;
    try {
      var access = await _permissions.check();
      if (_disposed) return;
      if (access != CameraAccess.granted && !_hasRequested) {
        _hasRequested = true;
        access = await _permissions.request();
      } else if (access == CameraAccess.denied &&
          state.status == ScannerStatus.permissionPermanentlyDenied) {
        // Android's passive check cannot tell "permanently denied" apart.
        access = CameraAccess.permanentlyDenied;
      }
      if (access != CameraAccess.granted) {
        _emit(
          ScannerState(
            status: switch (access) {
              CameraAccess.permanentlyDenied =>
                ScannerStatus.permissionPermanentlyDenied,
              CameraAccess.restricted => ScannerStatus.permissionRestricted,
              _ => ScannerStatus.permissionDenied,
            },
          ),
        );
        return;
      }
      if (_disposed || !_active) return;
      _emit(const ScannerState());
      final session = await _camera.open();
      if (_disposed || !_active) {
        await session.close();
        return;
      }
      _session = session;
      _emit(ScannerState(status: ScannerStatus.ready, session: session));
    } on CameraFailure catch (e) {
      _emit(ScannerState(status: ScannerStatus.error, message: e.message));
    } catch (e) {
      _emit(
        ScannerState(
          status: ScannerStatus.error,
          message: 'The camera could not be started: $e',
        ),
      );
    }
  }

  Future<void> _close() async {
    final session = _session;
    _session = null;
    if (session == null) return;
    // Drop the preview from the UI before releasing the native camera.
    _emit(const ScannerState(status: ScannerStatus.paused));
    try {
      await session.close();
    } catch (_) {
      // Nothing useful can be done if releasing fails.
    }
  }

  void _emit(ScannerState next) {
    if (!_disposed) state = next;
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.catchError((Object _) {});
    return result;
  }
}

final scannerControllerProvider =
    NotifierProvider.autoDispose<ScannerController, ScannerState>(
      ScannerController.new,
    );
