import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/engine_service.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(engineReportProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.memory),
            title: const Text('Native engine'),
            subtitle: Text(
              report.when(
                data: (r) => 'Version ${r.version}, self-test ${r.selfTest}',
                error: (e, _) => 'Unavailable: $e',
                loading: () => 'Checking...',
              ),
            ),
            trailing: IconButton(
              tooltip: 'Run again',
              icon: const Icon(Icons.refresh),
              onPressed: () => ref.invalidate(engineReportProvider),
            ),
          ),
        ],
      ),
    );
  }
}
