import 'dart:convert';

import 'package:http/http.dart' as http;\nimport 'package:http_parser/http_parser.dart';

/// Optional reverse-image lookup. The image is sent only after the UI has
/// obtained explicit consent for this individual search.
class ReverseImageSearchService {
  ReverseImageSearchService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;
  static const _baseUrl = String.fromEnvironment('PODOLSKY_API_BASE_URL');
  static const _apiKey = String.fromEnvironment('PODOLSKY_API_KEY');

  Future<String> search({
    required List<int> imageBytes,
    required String fileName,
    required String mimeType,
  }) async {
    final base = Uri.tryParse(_baseUrl);
    if (base == null ||
        !base.hasScheme ||
        !['https', 'http'].contains(base.scheme)) {
      throw StateError('O servidor PODOLSKY não está configurado.');
    }
    if (base.scheme != 'https' && !base.host.contains('localhost')) {
      throw StateError('A pesquisa de imagem exige uma ligação HTTPS segura.');
    }
    if (_apiKey.isEmpty) {
      throw StateError('A autenticação do servidor PODOLSKY não está configurada.');
    }
    final cleanPath = base.path.replaceFirst(RegExp(r'/+$'), '');
    final endpoint = base.replace(
      path: cleanPath.endsWith('/v1')
          ? '$cleanPath/osint/reverse-image'
          : '$cleanPath/v1/osint/reverse-image',
    );
    final request = http.MultipartRequest('POST', endpoint)
      ..headers['Authorization'] = 'Bearer $_apiKey'
      ..fields['consent'] = 'true'
      ..files.add(http.MultipartFile.fromBytes(
        'file',
        imageBytes,
        filename: fileName,
        contentType: _parseMime(mimeType),
      ));
    final streamed = await _client.send(request).timeout(
      const Duration(seconds: 45),
    );
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw http.ClientException(
        'Pesquisa reversa indisponível (HTTP ${response.statusCode}).',
        endpoint,
      );
    }
    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Resposta inválida da pesquisa reversa.');
    }
    return _formatReport(data);
  }

  MediaType _parseMime(String mimeType) {
    final parts = mimeType.split('/');
    if (parts.length != 2) return MediaType('application', 'octet-stream');
    return MediaType(parts[0], parts[1]);
  }

  String _formatReport(Map<String, dynamic> data) {
    final lines = <String>[
      'PESQUISA REVERSA DE IMAGEM',
      'Fornecedor: ${data['provider'] ?? 'serviço externo'}',
      '',
    ];
    void addLinks(String title, dynamic raw) {
      if (raw is! List) return;
      lines.add('$title: ${raw.length}');
      for (final item in raw.take(12)) {
        if (item is Map && item['url'] is String) {
          final label = item['page_title'] is String
              ? ' — ${item['page_title']}'
              : '';
          lines.add('- ${item['url']}$label');
        }
      }
      lines.add('');
    }
    addLinks('Correspondências exactas', data['full_matching_images']);
    addLinks('Correspondências parciais/cortes', data['partial_matching_images']);
    addLinks('Imagens visualmente semelhantes', data['visually_similar_images']);
    addLinks('Páginas que contêm correspondências', data['pages_with_matching_images']);
    final entities = data['web_entities'];
    if (entities is List && entities.isNotEmpty) {
      lines.add('Entidades associadas:');
      for (final item in entities.take(10)) {
        if (item is Map && item['description'] is String) {
          lines.add('- ${item['description']} (score: ${item['score']})');
        }
      }
    }
    lines.add('');
    lines.add('Limitação: semelhança visual não prova identidade, autoria, data ou localização.');
    lines.add('A imagem foi enviada ao fornecedor externo para esta pesquisa; o servidor PODOLSKY não a guarda.');
    return lines.join('\\n');
  }

  void dispose() => _client.close();
}
