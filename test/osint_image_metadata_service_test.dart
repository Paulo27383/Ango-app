import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/osint/osint_image_metadata_service.dart';

void main() {
  const service = OsintImageMetadataService();

  test('reports when a selected image has no supported EXIF block', () {
    final result = service.extract(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]));
    expect(result['Formato'], contains('Não foi encontrado'));
  });

  test('reads JPEG EXIF manufacturer and camera model locally', () {
    final result = service.extract(_jpegWithMakeAndModel());
    expect(result['Fabricante'], 'ACME');
    expect(result['Modelo'], 'Phone');
    expect(result['GPS'], 'Sem coordenadas GPS EXIF detectadas.');
    expect(service.createReport(_jpegWithMakeAndModel()),
        contains('não foi enviado para um servidor'));
  });
}

Uint8List _jpegWithMakeAndModel() {
  final tiff = Uint8List(49);
  final view = ByteData.sublistView(tiff);
  tiff[0] = 0x49;
  tiff[1] = 0x49;
  view.setUint16(2, 42, Endian.little);
  view.setUint32(4, 8, Endian.little);
  view.setUint16(8, 2, Endian.little);

  // Make: ASCII[5] at TIFF offset 38.
  view.setUint16(10, 0x010F, Endian.little);
  view.setUint16(12, 2, Endian.little);
  view.setUint32(14, 5, Endian.little);
  view.setUint32(18, 38, Endian.little);

  // Model: ASCII[6] at TIFF offset 43.
  view.setUint16(22, 0x0110, Endian.little);
  view.setUint16(24, 2, Endian.little);
  view.setUint32(26, 6, Endian.little);
  view.setUint32(30, 43, Endian.little);

  final make = 'ACME\u0000'.codeUnits;
  final model = 'Phone\u0000'.codeUnits;
  tiff.setRange(38, 43, make);
  tiff.setRange(43, 49, model);

  final payload = <int>[0x45, 0x78, 0x69, 0x66, 0, 0, ...tiff];
  final segmentLength = payload.length + 2;
  return Uint8List.fromList([
    0xFF, 0xD8, 0xFF, 0xE1,
    (segmentLength >> 8) & 0xFF,
    segmentLength & 0xFF,
    ...payload,
    0xFF, 0xD9,
  ]);
}
