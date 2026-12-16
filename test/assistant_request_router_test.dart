import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/assistant/assistant_request.dart';

void main() {
  const router = AssistantRequestRouter();

  test('uses remote model for a general question', () {
    final plan = router.plan(
      const AssistantRequest(text: 'Explica o que é programação.'),
    );

    expect(plan.provider, AssistantProvider.remote);
  });

  test('uses web for a question that asks for current information', () {
    final plan = router.plan(
      const AssistantRequest(text: 'Quais são as notícias de hoje?'),
    );

    expect(plan.provider, AssistantProvider.web);
    expect(plan.query, 'Quais são as notícias de hoje?');
  });

  test('removes the search command from the actual web query', () {
    final plan = router.plan(
      const AssistantRequest(
        text: 'Pesquisa na internet sobre inflação em Angola',
      ),
    );

    expect(plan.provider, AssistantProvider.web);
    expect(plan.query, 'inflação em Angola');
  });

  test('respects disabled web search', () {
    final plan = router.plan(
      const AssistantRequest(
        text: 'Qual é o preço atual?',
        allowWebSearch: false,
      ),
    );

    expect(plan.provider, AssistantProvider.remote);
  });
}
