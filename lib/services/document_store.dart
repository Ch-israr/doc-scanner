import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/scanned_document.dart';

/// Recent captures, newest first.
///
/// Phase 1 keeps these in memory only: the list is empty after an app restart
/// and the image files live in the OS cache. Persistence belongs to a later
/// phase.
class RecentDocuments extends Notifier<List<ScannedDocument>> {
  @override
  List<ScannedDocument> build() => const [];

  void add(ScannedDocument document) => state = [document, ...state];
}

final recentDocumentsProvider =
    NotifierProvider<RecentDocuments, List<ScannedDocument>>(
      RecentDocuments.new,
    );
