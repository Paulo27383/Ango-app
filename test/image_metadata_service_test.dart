import 'dart:typed_data';

import 'package:exif/exif.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:podolsky/core/osint/image_metadata_service.dart';

void main() {
  test('handles images with no EXIF metadata without throwing', () async {
    final service = ImageMetadataService();
    final report = await service.extractLocalReport(Uint8List(0));
    expect(report, contains('EXIF'));
  });

  test('re-encodes image pixels as JPEG without carrying EXIF metadata', () async {
    final source = img.Image(width: 8, height: 8);
    img.fill(source, color: img.ColorRgb8(20, 80, 120));
    final original = img.encodePng(source);
    final service = ImageMetadataService();

    final sanitized = service.sanitizeForCloudUpload(original);
    expect(sanitized.take(2).toList(), [0xff, 0xd8]);
    final tags = await readExifFromBytes(sanitized);
    expect(tags, isEmpty);
  });

  test('rejects empty or invalid image bytes for cloud sanitization', () {
    final service = ImageMetadataService();
    expect(
      () => service.sanitizeForCloudUpload(Uint8List(0)),
      throwsA(isA<FormatException>()),
    );
  });
}
