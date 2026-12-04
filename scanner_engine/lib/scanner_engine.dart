/// Safe Dart API over the native scanner engine.
library;

import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'src/scanner_engine_bindings.dart';

/// A position in source image pixels.
typedef EnginePoint = ({double x, double y});

/// Corners are clockwise: top-left, top-right, bottom-right, bottom-left.
typedef Detection = ({List<EnginePoint> corners, double confidence});

typedef RgbaImage = ({Uint8List rgba, int width, int height});

class ScannerEngineException implements Exception {
  const ScannerEngineException(this.operation, this.status);

  final String operation;
  final int status;

  @override
  String toString() => 'ScannerEngineException: $operation failed ($status)';
}

/// Owns one native engine. Call [dispose] when finished.
class ScannerEngine {
  ScannerEngine._(this._handle);

  Pointer<SeEngine> _handle;

  static String get version => seVersion().toDartString();

  static ScannerEngine create() => using((arena) {
    final out = arena<Pointer<SeEngine>>();
    _check('create', seEngineCreate(out));
    return ScannerEngine._(out.value);
  });

  bool get isDisposed => _handle == nullptr;

  int selfTest() {
    if (isDisposed) throw StateError('ScannerEngine has been disposed.');
    return using((arena) {
      final out = arena<Int32>();
      _check('selfTest', seEngineSelfTest(_handle, out));
      return out.value;
    });
  }

  /// Returns null when no convincing page outline is found.
  Detection? detect(RgbaImage image) {
    _ensureUsable(image);
    return using((arena) {
      final pixels = _copy(arena, image.rgba);
      final quad = arena<SeQuad>();
      final confidence = arena<Float>();
      final status = seDetectDocument(
        _handle,
        pixels,
        image.width,
        image.height,
        quad,
        confidence,
      );
      if (status == seNotFound) return null;
      _check('detect', status);
      return (
        corners: [
          for (var i = 0; i < 4; i++)
            (x: quad.ref.points[2 * i], y: quad.ref.points[2 * i + 1]),
        ],
        confidence: confidence.value,
      );
    }, calloc);
  }

  /// Flattens the page outlined by [corners] into a new image.
  RgbaImage warp(RgbaImage image, List<EnginePoint> corners) {
    _ensureUsable(image);
    if (corners.length != 4) {
      throw ArgumentError.value(corners, 'corners', 'Four corners required');
    }
    return using((arena) {
      final quad = arena<SeQuad>();
      for (var i = 0; i < 4; i++) {
        quad.ref.points[2 * i] = corners[i].x;
        quad.ref.points[2 * i + 1] = corners[i].y;
      }
      final width = arena<Int32>();
      final height = arena<Int32>();
      _check('warpSize', seWarpSize(quad, width, height));
      final length = width.value * height.value * 4;
      final pixels = _copy(arena, image.rgba);
      final out = arena<Uint8>(length);
      _check(
        'warp',
        seWarpPerspective(
          _handle,
          pixels,
          image.width,
          image.height,
          quad,
          out,
          width.value,
          height.value,
        ),
      );
      return (
        rgba: Uint8List.fromList(out.asTypedList(length)),
        width: width.value,
        height: height.value,
      );
    }, calloc);
  }

  void _ensureUsable(RgbaImage image) {
    if (isDisposed) throw StateError('ScannerEngine has been disposed.');
    if (image.rgba.length != image.width * image.height * 4) {
      throw ArgumentError('Pixel buffer does not match the image size.');
    }
  }

  static Pointer<Uint8> _copy(Allocator allocator, Uint8List bytes) {
    final pointer = allocator<Uint8>(bytes.length);
    pointer.asTypedList(bytes.length).setAll(0, bytes);
    return pointer;
  }

  /// Safe to call more than once.
  void dispose() {
    if (isDisposed) return;
    final handle = _handle;
    _handle = nullptr;
    _check('dispose', seEngineDestroy(handle));
  }

  static void _check(String operation, int status) {
    if (status != 0) throw ScannerEngineException(operation, status);
  }
}
