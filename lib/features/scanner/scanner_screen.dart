import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/routes.dart';

import 'framing_guide.dart';
import 'scanner_controller.dart';
import 'scanner_state.dart';

class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key});

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  late final AppLifecycleListener _lifecycle;

  ScannerController get _controller =>
      ref.read(scannerControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onInactive: () => unawaited(_controller.pause()),
      onResume: () => unawaited(_controller.resume()),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_controller.start());
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _captureAndReview() async {
    final path = await _controller.capture();
    // Replacing this route releases the camera while the page is reviewed.
    if (path != null && mounted) context.pushReplacement(Routes.review(path));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(scannerControllerProvider);
    ref.listen(scannerControllerProvider, (previous, next) {
      final message = next.message;
      if (next.status == ScannerStatus.ready &&
          message != null &&
          message != previous?.message) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      }
    });
    final ready = state.status == ScannerStatus.ready;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan'),
        actions: [
          IconButton(
            tooltip: state.flashOn ? 'Turn flash off' : 'Turn flash on',
            icon: Icon(state.flashOn ? Icons.flash_on : Icons.flash_off),
            onPressed: ready && !state.capturing
                ? () => unawaited(_controller.toggleFlash())
                : null,
          ),
        ],
      ),
      body: SafeArea(child: Center(child: _body(state))),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: ready
          ? FloatingActionButton.large(
              tooltip: 'Capture',
              onPressed: state.capturing
                  ? null
                  : () => unawaited(_captureAndReview()),
              child: state.capturing
                  ? const CircularProgressIndicator()
                  : const Icon(Icons.camera_alt),
            )
          : null,
    );
  }

  Widget _body(ScannerState state) {
    switch (state.status) {
      case ScannerStatus.initializing:
      case ScannerStatus.paused:
        return const CircularProgressIndicator();
      case ScannerStatus.ready:
        return Stack(
          children: [
            state.session!.buildPreview(),
            const Positioned.fill(child: FramingGuide()),
          ],
        );
      case ScannerStatus.permissionDenied:
        return _Notice(
          text: 'Camera permission is needed to scan documents.',
          action: 'Allow camera',
          onPressed: () => unawaited(_controller.retry()),
        );
      case ScannerStatus.permissionPermanentlyDenied:
        return _Notice(
          text: 'Camera access is blocked. Enable it in system settings.',
          action: 'Open settings',
          onPressed: () => unawaited(_controller.openSettings()),
        );
      case ScannerStatus.permissionRestricted:
        return const _Notice(
          text: 'Camera access is restricted on this device.',
        );
      case ScannerStatus.error:
        return _Notice(
          text: state.message ?? 'Camera error.',
          action: 'Try again',
          onPressed: () => unawaited(_controller.retry()),
        );
    }
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.action, this.onPressed});

  final String text;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.no_photography_outlined, size: 48),
          const SizedBox(height: 16),
          Text(text, textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onPressed, child: Text(action!)),
          ],
        ],
      ),
    );
  }
}
