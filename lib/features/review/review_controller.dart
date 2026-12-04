import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/page_quad.dart';
import '../../models/scanned_document.dart';
import '../../services/document_store.dart';
import '../../services/page_processing_service.dart';

/// Where the current corners came from.
enum CornerSource { detected, notFound, manual }

class ReviewState {
  const ReviewState({
    this.page,
    this.quad = const [],
    this.source = CornerSource.manual,
    this.busy = true,
    this.error,
  });

  final LoadedPage? page;
  final PageQuad quad;
  final CornerSource source;
  final bool busy;
  final String? error;

  bool get canCrop => page != null && !busy && isUsableQuad(quad);

  ReviewState copyWith({
    PageQuad? quad,
    CornerSource? source,
    bool? busy,
    String? error,
  }) => ReviewState(
    page: page,
    quad: quad ?? this.quad,
    source: source ?? this.source,
    busy: busy ?? this.busy,
    error: error,
  );
}

class ReviewController extends Notifier<ReviewState> {
  ReviewController(this.imagePath);

  final String imagePath;
  late PageProcessingService _service;
  LoadedPage? _page;
  bool _loading = false;

  @override
  ReviewState build() {
    _service = ref.watch(pageProcessingProvider);
    ref.onDispose(() => _page?.dispose());
    return const ReviewState();
  }

  Future<void> load() async {
    if (_loading || _page != null) return;
    _loading = true;
    try {
      final page = await _service.load(imagePath);
      if (!ref.mounted) {
        page.dispose();
        return;
      }
      _page = page;
      state = ReviewState(page: page);
      await detect();
    } catch (e) {
      if (ref.mounted) {
        state = ReviewState(busy: false, error: 'Could not open photo: $e');
      }
    } finally {
      _loading = false;
    }
  }

  Future<void> detect() async {
    final page = _page;
    if (page == null) return;
    state = state.copyWith(busy: true);
    // Starting handles for manual adjustment; not a detection result.
    final fallback = fullImageQuad(page.width, page.height, inset: 0.1);
    try {
      final found = await _service.detect(page);
      if (!ref.mounted) return;
      state = state.copyWith(
        quad: found ?? fallback,
        source: found == null ? CornerSource.notFound : CornerSource.detected,
        busy: false,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        quad: fallback,
        source: CornerSource.manual,
        busy: false,
        error: 'Detection failed: $e',
      );
    }
  }

  void moveCorner(int index, Offset delta) {
    final page = _page;
    if (page == null || state.busy) return;
    final quad = [...state.quad];
    final moved = quad[index] + delta;
    quad[index] = Offset(
      moved.dx.clamp(0, page.width),
      moved.dy.clamp(0, page.height),
    );
    state = state.copyWith(quad: quad, source: CornerSource.manual);
  }

  void useFullImage() {
    final page = _page;
    if (page == null || state.busy) return;
    state = state.copyWith(
      quad: fullImageQuad(page.width, page.height),
      source: CornerSource.manual,
    );
  }

  /// Flattens the page and adds it to recent documents.
  Future<bool> save() async {
    if (!state.canCrop) return false;
    final quad = state.quad;
    state = state.copyWith(busy: true);
    try {
      final path = await _service.crop(imagePath, _page!, quad);
      if (!ref.mounted) return false;
      ref
          .read(recentDocumentsProvider.notifier)
          .add(ScannedDocument(imagePath: path, capturedAt: DateTime.now()));
      // Stay busy: the screen closes now and a second save must not happen.
      return true;
    } catch (e) {
      if (ref.mounted) {
        state = state.copyWith(busy: false, error: 'Could not save page: $e');
      }
      return false;
    }
  }
}

final reviewControllerProvider = NotifierProvider.autoDispose
    .family<ReviewController, ReviewState, String>(ReviewController.new);
