import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'local_model_info.dart';
import '../network/network_access.dart';

typedef ModelDownloadProgress = void Function(double progress);

/// Downloads only after an explicit user action and validates the exact file.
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
    return _isVerifiedModel(file);
  }

  Future<File> install({
    required ModelDownloadProgress onProgress,
    bool allowMobileData = false,
  }) async {
    final destination = await modelFile();
    if (!await _hasAllowedNetwork(allowMobileData)) {
      throw StateError(
        'Sem ligação permitida. Liga o Wi-Fi ou confirma a utilização de dados móveis.',
      );
    }
    if (await _isVerifiedModel(destination)) return destination;

    final partial = File('${destination.path}.part');
    if (await partial.exists()) await partial.delete();

    final request = http.Request('GET', LocalModelInfo.selected.downloadUrl);
    request.headers['User-Agent'] = 'PodolskyAI/1.0';
    final response = await _client.send(request).timeout(
      const Duration(seconds: 30),
    );

    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'O servidor devolveu HTTP ${response.statusCode}.',
        uri: LocalModelInfo.selected.downloadUrl,
      );
    }

    const maximumModelBytes = 300 * 1024 * 1024;
    final totalBytes = response.contentLength ?? 0;
    if (totalBytes > maximumModelBytes) {
      throw const FormatException(
        'O ficheiro excede o limite de 300 MB. Download cancelado.',
      );
    }
    var receivedBytes = 0;
    final sink = partial.openWrite();

    try {
      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 30),
      )) {
        if (!await _hasAllowedNetwork(allowMobileData)) {
          throw StateError(
            'A ligação foi perdida ou mudou para dados móveis sem autorização. Download interrompido.',
          );
        }
        receivedBytes += chunk.length;
        if (receivedBytes > maximumModelBytes) {
          throw const FormatException(
            'O ficheiro excedeu o limite de 300 MB. Download cancelado.',
          );
        }
        sink.add(chunk);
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

    if (!await _isVerifiedModel(partial)) {
      await partial.delete();
      throw const FormatException(
        'A verificação SHA-256 falhou. O modelo foi rejeitado.',
      );
    }

    if (await destination.exists()) await destination.delete();
    return partial.rename(destination.path);
  }

  Future<bool> _hasAllowedNetwork(bool allowMobileData) async {
    final connections = await NetworkAccess.current();
    if (NetworkAccess.hasWifi(connections)) return true;
    return allowMobileData && NetworkAccess.hasMobileData(connections);
  }

  Future<bool> _isVerifiedModel(File file) async {
    if (!await file.exists()) return false;
    if (await file.length() < LocalModelInfo.selected.minimumFileBytes) {
      return false;
    }

    final handle = await file.open();
    try {
      final header = await handle.read(4);
      if (header.length != 4 ||
          header[0] != 0x47 ||
          header[1] != 0x47 ||
          header[2] != 0x55 ||
          header[3] != 0x46) {
        return false;
      }
    } finally {
      await handle.close();
    }

    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString().toLowerCase() ==
        LocalModelInfo.selected.sha256.toLowerCase();
  }

  void dispose() => _client.close();
}
