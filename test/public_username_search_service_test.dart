import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/assistant/assistant_engine.dart';
import 'package:podolsky/core/osint/public_username_search_service.dart';

void main() {
  group('PublicUsernameSearchService', () {
    test('builds a public-site query across supported networks', () {
      final query = PublicUsernameSearchService.buildQuery('@wyzen_01');
      expect(query, contains('"wyzen_01"'));
      expect(query, contains('site:instagram.com'));
      expect(query, contains('site:tiktok.com'));
      expect(query, contains('site:reddit.com'));
    });

    test('returns sources and warns about ambiguous identities', () async {
      String? sent;
      final service = PublicUsernameSearchService(
        search: (query) async {
          sent = query;
          return AssistantReply(
            text: 'Resultado público',
            sources: [Uri.https('example.com', '/')],
          );
        },
      );
      final result = await service.search('@wyzen_01');
      expect(sent, contains('wyzen_01'));
      expect(result.text, contains('Resultado público'));
      expect(result.text, contains('nomes iguais'));
      expect(result.sources, hasLength(1));
    });

    test('rejects malformed usernames before searching', () {
      expect(
        () => PublicUsernameSearchService.buildQuery('bad name<script>'),
        throwsArgumentError,
      );
    });
  });
}
