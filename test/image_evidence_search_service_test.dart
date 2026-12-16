import 'package:flutter_test/flutter_test.dart';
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

    test('rejects descriptions that are too short', () {
      expect(
        () => ImageEvidenceSearchService.buildQuery('céu'),
        throwsArgumentError,
      );
    });
  });
}
