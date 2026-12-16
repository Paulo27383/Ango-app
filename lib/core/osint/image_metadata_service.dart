import 'dart:typed_data';

import 'package:exif/exif.dart';

/// Reads useful camera/date/location metadata locally. The returned values are
/// never uploaded by this service.
class ImageMetadataService {
  Future<String> extractLocalReport(Uint8List bytes) async {
    try {
      final tags = await readExifFromBytes(bytes);
      if (tags.isEmpty) {
        return 'Metadados EXIF: não foram encontrados. A imagem pode ter sido comprimida ou ter os metadados removidos.';
      }

      const exactKeys = {
        'Image Make',
        'Image Model',
        'Image DateTime',
        'EXIF DateTimeOriginal',
        'EXIF DateTimeDigitized',
        'EXIF ExposureTime',
        'EXIF FNumber',
        'EXIF ISOSpeedRatings',
        'EXIF FocalLength',
        'EXIF LensModel',
        'GPS GPSLatitude',
        'GPS GPSLatitudeRef',
        'GPS GPSLongitude',
        'GPS GPSLongitudeRef',
        'GPS GPSAltitude',
        'GPS GPSAltitudeRef',
        'GPS GPSDate',
        'GPS GPSTimeStamp',
      };
      final selected = tags.entries
          .where((entry) => exactKeys.contains(entry.key))
          .take(20)
          .toList(growable: false);
      if (selected.isEmpty) {
        return 'Metadados EXIF encontrados, mas sem campos úteis de câmara, data ou GPS.';
      }
      final lines = <String>[
        'Metadados EXIF extraídos localmente (não enviados para a nuvem):',
        for (final entry in selected) '- ${entry.key}: ${entry.value}',
      ];
      if (selected.any((entry) => entry.key.startsWith('GPS '))) {
        lines.add('Aviso: as coordenadas GPS podem indicar onde a fotografia foi captada. Confirma a sua precisão antes de tirar conclusões.');
      }
      lines.add('Os metadados podem ser removidos, alterados ou estar incorretos; não provam por si só a origem da imagem.');
      return lines.join('\n');
    } catch (_) {
      return 'Não foi possível ler os metadados EXIF deste ficheiro. A imagem continua disponível para análise visual.';
    }
  }
}
