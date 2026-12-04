import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scanner_engine/scanner_engine.dart';

import '../models/page_quad.dart';

/// A decoded photo. The owner must call [dispose].
class LoadedPage {
  LoadedPage({required this.pixels, this.preview});

  final RgbaImage pixels;
  final ui.Image? preview;

  double get width => pixels.width.toDouble();
  double get height => pixels.height.toDouble();

  void dispose() => preview?.dispose();
}

abstract interface class PageProcessingService {
  Future<LoadedPage> load(String path);

  /// Null when no page is found.
  Future<PageQuad?> detect(LoadedPage page);

  /// Writes the flattened page next to the source and returns its path.
  Future<String> crop(String sourcePath, LoadedPage page, PageQuad quad);
}

/// Longest side decoded, to bound memory use on very large sensors.
const _maxSide = 4096;

class NativePageProcessingService implements PageProcessingService {
  const NativePageProcessingService();

  @override
  Future<LoadedPage> load(String path) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(
      await File(path).readAsBytes(),
    );
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (width, height) {
        if (width <= _maxSide && height <= _maxSide) {
          return const ui.TargetImageSize();
        }
        return width >= height
            ? const ui.TargetImageSize(width: _maxSide)
            : const ui.TargetImageSize(height: _maxSide);
      },
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final data = await image.toByteData();
    if (data == null) {
      image.dispose();
      throw const FormatException('The photo could not be decoded.');
    }
    return LoadedPage(
      pixels: (
        rgba: data.buffer.asUint8List(),
        width: image.width,
        height: image.height,
      ),
      preview: image,
    );
  }

  @override
  Future<PageQuad?> detect(LoadedPage page) async {
    final found = await _detectInBackground(page.pixels);
    if (found == null) return null;
    return [for (final p in found.corners) ui.Offset(p.x, p.y)];
  }

  @override
  Future<String> crop(String sourcePath, LoadedPage page, PageQuad quad) async {
    final flat = await _warpInBackground(page.pixels, [
      for (final p in quad) (x: p.dx, y: p.dy),
    ]);
    final decoded = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      flat.rgba,
      flat.width,
      flat.height,
      ui.PixelFormat.rgba8888,
      decoded.complete,
    );
    final image = await decoded.future;
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (png == null) throw const FormatException('PNG encoding failed.');
    final target =
        '$sourcePath.${DateTime.now().microsecondsSinceEpoch}.page.png';
    await File(target).writeAsBytes(png.buffer.asUint8List(), flush: true);
    return target;
  }
}

// Top-level so the isolate closures capture only sendable arguments.
Future<Detection?> _detectInBackground(RgbaImage image) => Isolate.run(() {
  final engine = ScannerEngine.create();
  try {
    return engine.detect(image);
  } finally {
    engine.dispose();
  }
});

Future<RgbaImage> _warpInBackground(
  RgbaImage image,
  List<EnginePoint> corners,
) => Isolate.run(() {
  final engine = ScannerEngine.create();
  try {
    return engine.warp(image, corners);
  } finally {
    engine.dispose();
  }
});

final pageProcessingProvider = Provider<PageProcessingService>(
  (ref) => const NativePageProcessingService(),
);
