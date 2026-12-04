import 'dart:typed_data';

import 'package:document_scanner/features/review/review_controller.dart';
import 'package:document_scanner/models/page_quad.dart';
import 'package:document_scanner/services/document_store.dart';
import 'package:document_scanner/services/page_processing_service.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeProcessing implements PageProcessingService {
  FakeProcessing(this.result);
  final PageQuad? result;

  @override
  Future<LoadedPage> load(String path) async => LoadedPage(
    pixels: (rgba: Uint8List(100 * 200 * 4), width: 100, height: 200),
  );
  @override
  Future<PageQuad?> detect(LoadedPage page) async => result;
  @override
  Future<String> crop(String s, LoadedPage p, PageQuad q) async => '$s.page';
}

void main() {
  final provider = reviewControllerProvider('/photo.jpg');

  Future<ProviderContainer> loaded(PageQuad? result) async {
    final c = ProviderContainer(
      overrides: [
        pageProcessingProvider.overrideWithValue(FakeProcessing(result)),
      ],
    );
    addTearDown(c.dispose);
    c.listen(provider, (_, _) {});
    await c.read(provider.notifier).load();
    return c;
  }

  test('reports when nothing is detected', () async {
    final c = await loaded(null);
    expect(c.read(provider).source, CornerSource.notFound);
  });

  test('crossed corners cannot be cropped', () async {
    final c = await loaded(fullImageQuad(100, 200));
    c.read(provider.notifier).moveCorner(0, const Offset(500, 500));
    expect(c.read(provider).quad.first, const Offset(100, 200));
    expect(c.read(provider).canCrop, isFalse);
  });

  test('saving adds the flattened page once', () async {
    final c = await loaded(fullImageQuad(100, 200));
    expect(await c.read(provider.notifier).save(), isTrue);
    expect(await c.read(provider.notifier).save(), isFalse);
    expect(c.read(recentDocumentsProvider).single.imagePath, '/photo.jpg.page');
  });
}
