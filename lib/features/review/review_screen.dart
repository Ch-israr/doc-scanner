import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/routes.dart';
import 'corner_editor.dart';
import 'review_controller.dart';

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key, required this.imagePath});

  final String imagePath;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  ReviewController get _controller =>
      ref.read(reviewControllerProvider(widget.imagePath).notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_controller.load());
    });
  }

  Future<void> _save() async {
    final saved = await _controller.save();
    if (saved && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(reviewControllerProvider(widget.imagePath));
    final page = state.page;
    final hint = state.error ??
        (state.busy
            ? 'Working...'
            : switch (state.source) {
                CornerSource.detected =>
                  'Page detected. Drag the corners to adjust.',
                CornerSource.notFound =>
                  'No page detected. Drag the corners onto the page.',
                CornerSource.manual => state.canCrop
                    ? 'Manual corners.'
                    : 'Corners cross or are too close. Adjust them.',
              });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Adjust page'),
        actions: [
          IconButton(
            tooltip: 'Retake',
            icon: const Icon(Icons.replay),
            onPressed: () => context.pushReplacement(Routes.scanner),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(hint, textAlign: TextAlign.center),
            ),
            if (state.busy) const LinearProgressIndicator(),
            Expanded(
              child: page == null || state.quad.isEmpty
                  ? const SizedBox.shrink()
                  : CornerEditor(
                      page: page,
                      quad: state.quad,
                      onMove: _controller.moveCorner,
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  TextButton(
                    onPressed: page == null || state.busy
                        ? null
                        : () => unawaited(_controller.detect()),
                    child: const Text('Detect again'),
                  ),
                  TextButton(
                    onPressed: page == null || state.busy
                        ? null
                        : _controller.useFullImage,
                    child: const Text('Full image'),
                  ),
                  FilledButton(
                    onPressed: state.canCrop ? () => unawaited(_save()) : null,
                    child: const Text('Crop and save'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
