import 'dart:convert';
import 'dart:typed_data';

/// Reads common EXIF fields from JPEG bytes without uploading the image.
class OsintImageMetadataService {
  const OsintImageMetadataService();

  Map<String, String> extract(Uint8List bytes) {
    final result = <String, String>{};
    final tiffOffset = _findExifTiff(bytes);
    if (tiffOffset == null) {
      return {'Formato': 'Não foi encontrado um bloco EXIF JPEG compatível.'};
    }
    try {
      final view = ByteData.sublistView(bytes);
      final order = _byteOrder(bytes, tiffOffset);
      if (order == null || _u16(view, tiffOffset + 2, order) != 42) {
        return {'Formato': 'Bloco EXIF inválido ou não suportado.'};
      }
      final ifd0 = tiffOffset + _u32(view, tiffOffset + 4, order);
      final root = _readIfd(bytes, view, tiffOffset, ifd0, order);
      _addText(result, 'Fabricante', _ascii(bytes, root[0x010F]));
      _addText(result, 'Modelo', _ascii(bytes, root[0x0110]));
      _addText(result, 'Software', _ascii(bytes, root[0x0131]));
      _addText(result, 'Data da imagem', _ascii(bytes, root[0x0132]));
      final orientation = _numbers(view, root[0x0112], order);
      if (orientation.isNotEmpty) {
        result['Orientação'] = orientation.first.toInt().toString();
      }
      final exifPointer = _numbers(view, root[0x8769], order);
      if (exifPointer.isNotEmpty) {
        final exif = _readIfd(bytes, view, tiffOffset,
            tiffOffset + exifPointer.first.toInt(), order);
        _addText(result, 'Data original', _ascii(bytes, exif[0x9003]));
        _addText(result, 'Data de digitalização', _ascii(bytes, exif[0x9004]));
      }
      final gpsPointer = _numbers(view, root[0x8825], order);
      if (gpsPointer.isNotEmpty) {
        final gps = _readIfd(bytes, view, tiffOffset,
            tiffOffset + gpsPointer.first.toInt(), order);
        final lat = _coordinate(view, gps[2], order);
        final lon = _coordinate(view, gps[4], order);
        if (lat != null && lon != null) {
          final latRef = _ascii(bytes, gps[1])?.trim().toUpperCase();
          final lonRef = _ascii(bytes, gps[3])?.trim().toUpperCase();
          final signedLat = latRef == 'S' ? -lat : lat;
          final signedLon = lonRef == 'W' ? -lon : lon;
          result['GPS'] =
              '\${signedLat.toStringAsFixed(6)}, \${signedLon.toStringAsFixed(6)}';
          result['Aviso GPS'] =
              'Estas coordenadas podem revelar onde a fotografia foi captada. Confirma antes de partilhar o relatório.';
        } else {
          result['GPS'] = 'O bloco GPS existe, mas as coordenadas não puderam ser lidas.';
        }
      } else {
        result['GPS'] = 'Sem coordenadas GPS EXIF detectadas.';
      }
      if (result.isEmpty) {
        result['EXIF'] = 'O bloco existe, mas não contém os campos comuns suportados.';
      }
      return result;
    } on FormatException {
      return {'Formato': 'Metadados EXIF incompletos ou inválidos.'};
    } on RangeError {
      return {'Formato': 'Metadados EXIF truncados ou inválidos.'};
    }
  }

  String createReport(Uint8List bytes) {
    final fields = extract(bytes);
    final lines = fields.entries.map((entry) => '\${entry.key}: \${entry.value}');
    return 'ANÁLISE LOCAL DE FOTOGRAFIA\n'
        'A imagem foi analisada no dispositivo. O ficheiro não foi enviado para um servidor.\n\n'
        '\${lines.join('\n')}\n\n'
        'Limitação: EXIF pode estar ausente, editado ou removido por aplicações. '
        'A data e o dispositivo registados não provam, por si só, a autenticidade ou o local real.';
  }

  int? _findExifTiff(Uint8List bytes) {
    if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return null;
    var offset = 2;
    while (offset + 4 <= bytes.length) {
      if (bytes[offset] != 0xFF) {
        offset++;
        continue;
      }
      while (offset < bytes.length && bytes[offset] == 0xFF) {
        offset++;
      }
      if (offset >= bytes.length) break;
      final marker = bytes[offset++];
      if (marker == 0xD9 || marker == 0xDA) break;
      if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) continue;
      if (offset + 2 > bytes.length) break;
      final length = (bytes[offset] << 8) | bytes[offset + 1];
      if (length < 2 || offset + length > bytes.length) break;
      final dataStart = offset + 2;
      if (marker == 0xE1 && length >= 8 &&
          bytes[dataStart] == 0x45 && bytes[dataStart + 1] == 0x78 &&
          bytes[dataStart + 2] == 0x69 && bytes[dataStart + 3] == 0x66 &&
          bytes[dataStart + 4] == 0 && bytes[dataStart + 5] == 0) {
        return dataStart + 6;
      }
      offset += length;
    }
    return null;
  }

  Endian? _byteOrder(Uint8List bytes, int offset) {
    if (offset + 2 > bytes.length) return null;
    if (bytes[offset] == 0x49 && bytes[offset + 1] == 0x49) return Endian.little;
    if (bytes[offset] == 0x4D && bytes[offset + 1] == 0x4D) return Endian.big;
    return null;
  }

  int _u16(ByteData view, int offset, Endian order) =>
      view.getUint16(offset, order);

  int _u32(ByteData view, int offset, Endian order) =>
      view.getUint32(offset, order);

  Map<int, _ExifEntry> _readIfd(
    Uint8List bytes, ByteData view, int base, int offset, Endian order,
  ) {
    if (offset < base || offset + 2 > bytes.length) {
      throw const FormatException('Invalid IFD');
    }
    final count = _u16(view, offset, order);
    if (count > 512 || offset + 2 + count * 12 > bytes.length) {
      throw const FormatException('Invalid IFD size');
    }
    final entries = <int, _ExifEntry>{};
    for (var i = 0; i < count; i++) {
      final entryOffset = offset + 2 + i * 12;
      final tag = _u16(view, entryOffset, order);
      final type = _u16(view, entryOffset + 2, order);
      final itemCount = _u32(view, entryOffset + 4, order);
      final unitSize = switch (type) {
        1 || 2 || 7 => 1,
        3 => 2,
        4 || 9 => 4,
        5 || 10 => 8,
        _ => 0,
      };
      if (unitSize == 0 || itemCount > 4096) continue;
      final total = unitSize * itemCount;
      final dataOffset = total <= 4
          ? entryOffset + 8
          : base + _u32(view, entryOffset + 8, order);
      if (dataOffset < 0 || dataOffset + total > bytes.length) continue;
      entries[tag] = _ExifEntry(type, itemCount, dataOffset);
    }
    return entries;
  }

  String? _ascii(Uint8List bytes, _ExifEntry? entry) {
    if (entry == null || entry.type != 2 || entry.count == 0) return null;
    final end = entry.offset + entry.count;
    if (entry.offset < 0 || end > bytes.length) return null;
    final value = latin1.decode(bytes.sublist(entry.offset, end), allowInvalid: true)
        .replaceAll('\u0000', '').trim();
    return value.isEmpty ? null : value;
  }

  List<double> _numbers(ByteData view, _ExifEntry? entry, Endian order) {
    if (entry == null) return const [];
    final values = <double>[];
    for (var i = 0; i < entry.count; i++) {
      final offset = entry.offset;
      switch (entry.type) {
        case 3:
          values.add(view.getUint16(offset + i * 2, order).toDouble());
          break;
        case 4:
          values.add(view.getUint32(offset + i * 4, order).toDouble());
          break;
        case 5:
          final numerator = view.getUint32(offset + i * 8, order);
          final denominator = view.getUint32(offset + i * 8 + 4, order);
          values.add(denominator == 0 ? 0 : numerator / denominator);
          break;
        default:
          return const [];
      }
    }
    return values;
  }

  double? _coordinate(ByteData view, _ExifEntry? entry, Endian order) {
    final values = _numbers(view, entry, order);
    if (values.length < 3) return null;
    return values[0] + values[1] / 60 + values[2] / 3600;
  }

  void _addText(Map<String, String> result, String key, String? value) {
    if (value != null && value.isNotEmpty) result[key] = value;
  }
}

class _ExifEntry {
  const _ExifEntry(this.type, this.count, this.offset);
  final int type;
  final int count;
  final int offset;
}
