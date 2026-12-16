import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/assistant/assistant_engine.dart';
import 'package:podolsky/core/osint/image_evidence_search_service.dart';

void main() {
  group('ImageEvidenceSearchService', () {
    test('builds a bounded text query from the first visual paragraph', () {
      final query = ImageEvidenceSearchService.buildQuery(
        'Uma ponte de pedra sobre um rio azul.\nTexto adicional que não deve entrar.',
      );
      expect(query, 'fotografia imagem Uma ponte de pedra sobre um rio azul.');
    });

    test('limits query size to avoid sending excessive description data', () {
      final query = ImageEvidenceSearchService.buildQuery('A' * 500);
      expect(query.length, lessThanOrEqualTo('fotografia imagem '.length + 240));
    });

    test('passes only the bounded text query to the public search provider', () async {
      String? receivedQuery;
      final service = ImageEvidenceSearchService(
        search: (query) async {
          receivedQuery = query;
          return const AssistantReply(text: 'Resultados públicos.');
        },
      );
      final reply = await service.searchDescription(
        'Uma ponte de pedra sobre um rio azul.\nDetalhes adicionais.',
      );
      expect(receivedQuery, 'fotografia imagem Uma ponte de pedra sobre um rio azul.');
      expect(reply.text, 'Resultados públicos.');
    });

    test('rejects descriptions that are too short', () {
      expect(
        () => ImageEvidenceSearchService.buildQuery('céu'),
        throwsArgumentError,
      );
    });
  });
}
