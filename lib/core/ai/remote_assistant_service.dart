import 'dart:convert';

import 'package:http/http.dart' as http;

import '../assistant/assistant_engine.dart';
import '../assistant/assistant_request.dart';

/// OpenAI-compatible remote inference. Secrets are injected at build time,
/// never committed to the repository or embedded as a default credential.
class RemoteAssistantService implements AssistantProviderService {
  RemoteAssistantService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;
  static const _baseUrl = String.fromEnvironment('PODOLSKY_API_BASE_URL');
  static const _apiKey = String.fromEnvironment('PODOLSKY_API_KEY');
  static const _model = String.fromEnvironment(
    'PODOLSKY_MODEL',
    defaultValue: 'podolsky',
  );

  @override
  bool get isReady => _baseUrl.trim().isNotEmpty && _apiKey.trim().isNotEmpty;

  @override
  Future<AssistantReply> answer(
    String prompt, {
    List<AssistantContextMessage> history = const <AssistantContextMessage>[],
  }) async {
    if (!isReady) {
      throw StateError(
        'O motor PODOLSKY requer URL do servidor e token de acesso configurados.'
        'É necessário ligar um servidor de inferência compatível.',
      );
    }

    final base = Uri.tryParse(_baseUrl);
    if (base == null ||
        !base.hasScheme ||
        !['http', 'https'].contains(base.scheme) ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasFragment) {
      throw StateError(
        'PODOLSKY_API_BASE_URL não é um endereço HTTP/HTTPS válido.',
      );
    }
    final isLoopback = base.host == 'localhost' ||
        base.host == '127.0.0.1' ||
        base.host == '::1';
    if (base.scheme != 'https' && !isLoopback) {
      throw StateError(
        'O servidor PODOLSKY deve usar HTTPS fora do próprio dispositivo.',
      );
    }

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
            if (_apiKey.isNotEmpty) 'Authorization': 'Bearer $_apiKey',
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
