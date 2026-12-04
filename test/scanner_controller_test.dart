import 'package:document_scanner/features/scanner/scanner_controller.dart';
import 'package:document_scanner/features/scanner/scanner_state.dart';
import 'package:document_scanner/services/camera_permission_service.dart';
import 'package:document_scanner/services/camera_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeSession implements CameraSession {
  bool closed = false;

  @override
  Widget buildPreview() => const SizedBox();
  @override
  Future<void> setFlash(bool enabled) async {}
  @override
  Future<String> capture() async => '/fake/page.jpg';
  @override
  Future<void> close() async => closed = true;
}

class FakeCamera implements CameraService {
  final sessions = <FakeSession>[];
  CameraFailure? failure;

  @override
  Future<CameraSession> open() async {
    if (failure != null) throw failure!;
    sessions.add(FakeSession());
    return sessions.last;
  }
}

class FakePermission implements CameraPermissionService {
  FakePermission(this.onRequest);
  CameraAccess onRequest;
  CameraAccess current = CameraAccess.denied;
  int requests = 0;

  @override
  Future<CameraAccess> check() async => current;
  @override
  Future<CameraAccess> request() async {
    requests++;
    if (onRequest == CameraAccess.granted) current = onRequest;
    return onRequest;
  }

  @override
  Future<bool> openSettings() async => true;
}

void main() {
  late FakeCamera camera;

  ProviderContainer setUpContainer(FakePermission permission) {
    camera = FakeCamera();
    final container = ProviderContainer(
      overrides: [
        cameraServiceProvider.overrideWithValue(camera),
        cameraPermissionProvider.overrideWithValue(permission),
      ],
    );
    addTearDown(container.dispose);
    container.listen(scannerControllerProvider, (_, _) {});
    return container;
  }

  test('opens, captures, pauses and resumes without leaking', () async {
    final c = setUpContainer(FakePermission(CameraAccess.granted));
    final controller = c.read(scannerControllerProvider.notifier);

    await controller.start();
    expect(c.read(scannerControllerProvider).status, ScannerStatus.ready);
    expect(await controller.capture(), '/fake/page.jpg');

    await controller.pause();
    expect(camera.sessions.single.closed, isTrue);
    await controller.resume();
    expect(camera.sessions, hasLength(2));
    expect(camera.sessions.last.closed, isFalse);
  });

  test('pause during startup leaves no camera open', () async {
    final c = setUpContainer(FakePermission(CameraAccess.granted));
    final controller = c.read(scannerControllerProvider.notifier);

    final starting = controller.start();
    await controller.pause();
    await starting;
    expect(camera.sessions.where((s) => !s.closed), isEmpty);
  });

  test('permanent denial survives resume without re-prompting', () async {
    final permission = FakePermission(CameraAccess.permanentlyDenied);
    final c = setUpContainer(permission);
    final controller = c.read(scannerControllerProvider.notifier);

    await controller.start();
    await controller.pause();
    await controller.resume();
    expect(permission.requests, 1);
    expect(
      c.read(scannerControllerProvider).status,
      ScannerStatus.permissionPermanentlyDenied,
    );
  });

  test('initialization failure becomes an error state', () async {
    final c = setUpContainer(FakePermission(CameraAccess.granted));
    camera.failure = const CameraFailure('boom');

    await c.read(scannerControllerProvider.notifier).start();
    expect(c.read(scannerControllerProvider).status, ScannerStatus.error);
    expect(c.read(scannerControllerProvider).message, 'boom');
  });
}
