import 'package:document_scanner/app/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('home shows branding, New Scan and empty state', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: DocumentScannerApp()));
    await tester.pumpAndSettle();

    expect(find.text('Document Scanner'), findsOneWidget);
    expect(find.text('New Scan'), findsOneWidget);
    expect(find.text('No documents yet'), findsOneWidget);
    expect(find.byTooltip('Settings'), findsOneWidget);
  });
}
