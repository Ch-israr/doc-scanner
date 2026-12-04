import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scanner_engine/scanner_engine.dart';

/// Result of a round trip through the native engine.
typedef EngineReport = ({String version, int selfTest});

EngineReport runEngineSelfTest() {
  final engine = ScannerEngine.create();
  try {
    return (version: ScannerEngine.version, selfTest: engine.selfTest());
  } finally {
    engine.dispose();
  }
}

final engineReportProvider = FutureProvider<EngineReport>(
  (ref) async => runEngineSelfTest(),
  retry: (_, _) => null,
);
