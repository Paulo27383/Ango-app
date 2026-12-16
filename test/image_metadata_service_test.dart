import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/osint/image_metadata_service.dart';

void main() {
  test('handles images with no EXIF metadata without throwing', () async {
    final service = ImageMetadataService();
    final report = await service.extractLocalReport(Uint8List(0));
    expect(report, contains('EXIF'));
  });
}
