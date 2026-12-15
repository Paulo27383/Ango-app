import 'dart:convert';

import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;

import '../assistant/assistant_engine.dart';
import '../assistant/assistant_request.dart';
import '../network/network_access.dart';

/// Lightweight public web search. Sends only the current prompt to DuckDuckGo.
class DuckDuckGoSearchService implements AssistantProviderService {
  DuckDuckGoSearchService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  @override
  bool get isReady => true;

  @override
  Future<AssistantReply> answer(
    String prompt, {
    List<AssistantContextMessage> history = const <AssistantContextMessage>[],
  }) async {
    if (!await NetworkAccess.isAvailable()) {
      throw StateError(
        'Sem ligação à Internet. Liga o Wi-Fi ou os dados móveis e tenta novamente.',
      );
    }
    final uri = Uri.https('html.duckduckgo.com', '/html/', {'q': prompt});
    final request = http.Request('GET', uri)
      ..headers.addAll(const {
        'User-Agent': 'Mozilla/5.0 (compatible; PODOLSKY-AI/1.0)',
        'Accept': 'text/html',
      });
    final response = await _client.send(request).timeout(
      const Duration(seconds: 18),
    );

    if (response.statusCode != 200) {
      throw http.ClientException(
        'Pesquisa Web indisponível (HTTP ${response.statusCode}).',
        uri,
      );
    }

    final htmlBytes = <int>[];
    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 20),
    )) {
      if (!await NetworkAccess.isAvailable()) {
        throw StateError(
          'A ligação à Internet foi perdida durante a pesquisa. Pedido interrompido.',
        );
      }
      htmlBytes.addAll(chunk);
      if (htmlBytes.length > 1024 * 1024) {
        throw StateError(
          'A página de pesquisa excedeu o limite de 1 MB e foi interrompida '
          'para controlar o consumo de dados.',
        );
      }
    }
    final document = html_parser.parse(
      utf8.decode(htmlBytes, allowMalformed: true),
    );
    final links = document.querySelectorAll('.result__a');
    final snippets = document.querySelectorAll('.result__snippet');
    final results = <String>[];
    final sources = <Uri>[];

    for (var i = 0; i < links.length && results.length < 5; i++) {
      final anchor = links[i];
      final title = anchor.text.trim();
      final rawHref = anchor.attributes['href'];
      if (title.isEmpty || rawHref == null) continue;

      final resolved = _resolveResultUrl(rawHref);
      if (resolved == null || !['http', 'https'].contains(resolved.scheme)) {
        continue;
      }

      final snippet = i < snippets.length ? snippets[i].text.trim() : '';
      results.add('${results.length + 1}. $title'
          '${snippet.isEmpty ? '' : '\n$snippet'}'
          '\nFonte: $resolved');
      sources.add(resolved);
    }

    if (results.isEmpty) {
      throw StateError('A pesquisa não devolveu resultados utilizáveis.');
    }

    final answer = StringBuffer()
      ..writeln('Encontrei estes resultados na Internet para: “$prompt”')
      ..writeln()
      ..write(results.join('\n\n'));

    return AssistantReply(text: answer.toString(), sources: sources);
  }

  Uri? _resolveResultUrl(String value) {
    final parsed = Uri.tryParse(value);
    if (parsed == null) return null;
    if (parsed.host.contains('duckduckgo.com')) {
      final destination = parsed.queryParameters['uddg'];
      return destination == null ? null : Uri.tryParse(destination);
    }
    if (parsed.hasScheme) return parsed;
    return Uri.tryParse('https://$value');
  }

  void dispose() => _client.close();
}
