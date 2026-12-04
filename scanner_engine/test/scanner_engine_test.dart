import 'dart:typed_data';

import 'package:scanner_engine/scanner_engine.dart';
import 'package:test/test.dart';

void main() {
  test('detects and flattens a page', () {
    const w = 640, h = 480;
    final rgba = Uint8List(w * h * 4)..fillRange(0, w * h * 4, 40);
    for (var y = 60; y < 420; y++) {
      rgba.fillRange((y * w + 170) * 4, (y * w + 470) * 4, 230);
    }
    final image = (rgba: rgba, width: w, height: h);
    final engine = ScannerEngine.create();
    addTearDown(engine.dispose);
    final detection = engine.detect(image)!;
    expect(detection.corners.first.x, closeTo(170, 5));
    expect(detection.corners.first.y, closeTo(60, 5));
    final page = engine.warp(image, detection.corners);
    expect(page.width, closeTo(300, 10));
    expect(page.height, closeTo(360, 10));
  });

  test('native round trip', () {
    final engine = ScannerEngine.create();
    expect(ScannerEngine.version, '0.2.0');
    expect(engine.selfTest(), 42);
    engine.dispose();
    engine.dispose();
    expect(engine.isDisposed, isTrue);
    expect(engine.selfTest, throwsStateError);
  });
}
