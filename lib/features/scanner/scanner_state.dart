import '../../services/camera_service.dart';

enum ScannerStatus {
  initializing,
  ready,
  paused,
  permissionDenied,
  permissionPermanentlyDenied,
  permissionRestricted,
  error,
}

class ScannerState {
  const ScannerState({
    this.status = ScannerStatus.initializing,
    this.session,
    this.flashOn = false,
    this.capturing = false,
    this.message,
  });

  final ScannerStatus status;
  final CameraSession? session;
  final bool flashOn;
  final bool capturing;

  /// Error text for [ScannerStatus.error], or a transient failure while ready.
  final String? message;

  ScannerState copyWith({bool? flashOn, bool? capturing, String? message}) =>
      ScannerState(
        status: status,
        session: session,
        flashOn: flashOn ?? this.flashOn,
        capturing: capturing ?? this.capturing,
        message: message,
      );
}
