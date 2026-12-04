/// A captured page. Later phases can add corners, OCR text and export data.
class ScannedDocument {
  const ScannedDocument({required this.imagePath, required this.capturedAt});

  final String imagePath;
  final DateTime capturedAt;
}
