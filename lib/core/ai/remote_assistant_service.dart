import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../assistant/assistant_engine.dart';
import '../assistant/assistant_request.dart';

/// Remote inference configuration is entered by the device owner and stored
/// with Android Keystore-backed secure storage. No API key is compiled in.
class RemoteAssistantService implements AssistantProviderService {
  RemoteAssistantService({
    http.Client? client,
    FlutterSecureStorage? storage,
  })  : _client = client ?? http.Client(),
        _storage = storage ?? const FlutterSecureStorage();

  final http.Client _client;
  final FlutterSecureStorage _storage;
  String _baseUrl = '';
  String _apiKey = '';
  static const _model = String.fromEnvironment(
    'PODOLSKY_MODEL',
    defaultValue: 'podolsky',
  );

  String get configuredBaseUrl => _baseUrl;
  bool get hasAccessToken => _apiKey.isNotEmpty;

  Future<void> loadConfiguration() async {
    _baseUrl = await _storage.read(key: 'podolsky_api_base_url') ?? '';
    _apiKey = await _storage.read(key: 'podolsky_api_token') ?? '';
  }

  @override
  bool get isReady => _baseUrl.trim().isNotEmpty && _apiKey.trim().isNotEmpty;

  Future<void> configure({
    required String baseUrl,
    required String accessToken,
  }) async {
    final normalizedUrl = baseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    final parsed = Uri.tryParse(normalizedUrl);
    if (parsed == null ||
        !parsed.hasScheme ||
        !['http', 'https'].contains(parsed.scheme) ||
        parsed.host.isEmpty ||
        parsed.userInfo.isNotEmpty ||
        parsed.hasFragment) {
      throw ArgumentError('Indica um endereço HTTP/HTTPS válido.');
    }
    final isLoopback = parsed.host == 'localhost' ||
        parsed.host == '127.0.0.1' ||
        parsed.host == '::1';
    if (parsed.scheme != 'https' && !isLoopback) {
      throw ArgumentError('O servidor remoto tem de usar HTTPS.');
    }
    if (accessToken.trim().isEmpty) {
      throw ArgumentError('O token de acesso não pode estar vazio.');
    }

    await _storage.write(key: 'podolsky_api_base_url', value: normalizedUrl);
    await _storage.write(key: 'podolsky_api_token', value: accessToken.trim());
    _baseUrl = normalizedUrl;
    _apiKey = accessToken.trim();
  }

  Future<void> clearConfiguration() async {
    await _storage.delete(key: 'podolsky_api_base_url');
    await _storage.delete(key: 'podolsky_api_token');
    _baseUrl = '';
    _apiKey = '';
  }

  @override
  Future<AssistantReply> answer(
    String prompt, {
    List<AssistantContextMessage> history = const <AssistantContextMessage>[],
  }) async {
    if (!isReady) {
      throw StateError(
        'O motor PODOLSKY requer o endereço do servidor e um token configurados nas definições.',
      );
    }

    final base = Uri.parse(_baseUrl);
    final cleanPath = base.path.replaceFirst(RegExp(r'/+$'), '');
    final endpoint = cleanPath.endsWith('/chat/completions')
        ? base
        : base.replace(
            path: cleanPath.endsWith('/v1')
                ? '$cleanPath/chat/completions'
                : '$cleanPath/v1/chat/completions',
          );

    final messages = <Map<String, String>>[
      {
        'role': 'system',
        'content': 'És a PODOLSKY AI. Responde em português claro, '
            'com rigor e transparência. Não inventes fontes, factos ou '
            'capacidades. Distingue factos, inferências e incertezas. '
            'Em pedidos OSINT, usa apenas dados públicos ou autorizados; '
            'não identifiques pessoas privadas por reconhecimento facial, '
            'não reveles moradas privadas nem facilites perseguição.',
      },
      ...history
          .where((m) => ['user', 'assistant'].contains(m.role))
          .take(8)
          .map((m) => {'role': m.role, 'content': m.content}),
      {'role': 'user', 'content': prompt},
    ];

    final response = await _client
        .post(
          endpoint,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $_apiKey',
          },
          body: jsonEncode({
            'model': _model,
            'messages': messages,
            'temperature': 0.5,
          }),
        )
        .timeout(const Duration(seconds: 75));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw http.ClientException(
        'Servidor PODOLSKY respondeu HTTP ${response.statusCode}.',
        endpoint,
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Resposta inválida do servidor PODOLSKY.');
    }
    final choices = decoded['choices'];
    final content = choices is List && choices.isNotEmpty
        ? (choices.first is Map
            ? (choices.first['message'] is Map
                ? choices.first['message']['content']
                : null)
            : null)
        : null;
    if (content is! String || content.trim().isEmpty) {
      throw const FormatException(
        'O servidor PODOLSKY devolveu uma resposta vazia.',
      );
    }
    return AssistantReply(text: content.trim());
  }

  void dispose() => _client.close();
}
