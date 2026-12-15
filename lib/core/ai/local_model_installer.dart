import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'local_model_info.dart';

typedef ModelDownloadProgress = void Function(double progress);

/// Downloads the model only when the user explicitly requests installation.
/// The temporary file is promoted only after basic GGUF and size validation.
class LocalModelInstaller {
  LocalModelInstaller({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  Future<File> modelFile() async {
    final directory = await getApplicationSupportDirectory();
    return File('${directory.path}/${LocalModelInfo.selected.fileName}');
  }

  Future<bool> isInstalled() async {
    final file = await modelFile();
    if (!await file.exists()) return false;
    return _isValidGguf(file);
  }

  Future<File> install({
    required ModelDownloadProgress onProgress,
  }) async {
    final destination = await modelFile();
    if (await _isValidGguf(destination)) return destination;

    final partial = File('${destination.path}.part');
    if (await partial.exists()) await partial.delete();

    final request = http.Request('GET', LocalModelInfo.selected.downloadUrl);
    request.headers['User-Agent'] = 'PodolskyAI/1.0';
    final response = await _client.send(request);

    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'O servidor devolveu HTTP ${response.statusCode}.',
        uri: LocalModelInfo.selected.downloadUrl,
      );
    }

    final totalBytes = response.contentLength ?? 0;
    var receivedBytes = 0;
    final sink = partial.openWrite();

    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0) {
          onProgress((receivedBytes / totalBytes).clamp(0.0, 1.0).toDouble());
        }
      }
      await sink.flush();
    } catch (_) {
      await sink.close();
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
    await sink.close();

    if (receivedBytes < LocalModelInfo.selected.minimumFileBytes) {
      await partial.delete();
      throw const FormatException('O ficheiro recebido está incompleto.');
    }

    if (!await _isValidGguf(partial)) {
      await partial.delete();
      throw const FormatException('O ficheiro recebido não é um modelo GGUF válido.');
    }

    if (await destination.exists()) await destination.delete();
    return partial.rename(destination.path);
  }

  Future<bool> _isValidGguf(File file) async {
    if (!await file.exists()) return false;
    if (await file.length() < LocalModelInfo.selected.minimumFileBytes) {
      return false;
    }
    final handle = await file.open();
    try {
      final header = await handle.read(4);
      return header.length == 4 &&
          header[0] == 0x47 &&
          header[1] == 0x47 &&
          header[2] == 0x55 &&
          header[3] == 0x46;
    } finally {
      await handle.close();
    }
  }

  void dispose() => _client.close();
}
