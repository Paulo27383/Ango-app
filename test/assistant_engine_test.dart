import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/assistant/assistant_engine.dart';
import 'package:podolsky/core/assistant/assistant_request.dart';

void main() {
  group('AssistantEngine cloud-only flow', () {
    test('searches public web then sends evidence to Cloudflare', () async {
      final source = Uri.https('example.com', '/article');
      final web = _FakeProvider(
        reply: AssistantReply(
          text: '1. Resultado público.\nFonte: $source',
          sources: [source],
        ),
      );
      final cloud = _FakeProvider(
        reply: const AssistantReply(text: 'Resumo com fonte [1].'),
      );
      final engine = AssistantEngine(
        router: const AssistantRequestRouter(),
        webService: web,
        cloudService: cloud,
      );

      final reply = await engine.respond(const AssistantRequest(
        text: 'Pesquisa na internet sobre segurança digital atual',
      ));

      expect(web.prompts, hasLength(1));
      expect(web.prompts.single, 'segurança digital atual');
      expect(cloud.prompts, hasLength(1));
      expect(cloud.prompts.single, contains(source.toString()));
      expect(reply.text, contains('[1]'));
      expect(reply.sources, [source]);
    });

    test('does not call cloud if required web search fails', () async {
      final web = _FakeProvider(error: StateError('Pesquisa indisponível'));
      final cloud = _FakeProvider(
        reply: const AssistantReply(text: 'Não deve ser chamado.'),
      );
      final engine = AssistantEngine(
        router: const AssistantRequestRouter(),
        webService: web,
        cloudService: cloud,
      );

      await expectLater(
        engine.respond(const AssistantRequest(
          text: 'Pesquisa na internet sobre a cotação atual',
        )),
        throwsA(isA<StateError>()),
      );
      expect(cloud.prompts, isEmpty);
    });

    test('ordinary chat always goes to Cloudflare', () async {
      final web = _FakeProvider(
        reply: const AssistantReply(text: 'Não deve pesquisar.'),
      );
      final cloud = _FakeProvider(
        reply: const AssistantReply(text: 'Olá!'),
      );
      final engine = AssistantEngine(
        router: const AssistantRequestRouter(),
        webService: web,
        cloudService: cloud,
      );

      final reply = await engine.respond(
        const AssistantRequest(text: 'Olá, PODOLSKY'),
      );

      expect(reply.text, 'Olá!');
      expect(web.prompts, isEmpty);
      expect(cloud.prompts, ['Olá, PODOLSKY']);
    });

    test('cloud failure is surfaced without another AI fallback', () async {
      final web = _FakeProvider(
        reply: const AssistantReply(text: 'Pesquisa não solicitada.'),
      );
      final cloud = _FakeProvider(error: StateError('quota esgotada'));
      final engine = AssistantEngine(
        router: const AssistantRequestRouter(),
        webService: web,
        cloudService: cloud,
      );

      await expectLater(
        engine.respond(const AssistantRequest(text: 'Explica programação')),
        throwsA(isA<StateError>()),
      );
      expect(cloud.prompts, hasLength(1));
    });
  });
}

class _FakeProvider implements AssistantProviderService {
  _FakeProvider({this.reply, this.error});

  final AssistantReply? reply;
  final Object? error;
  final List<String> prompts = [];

  @override
  bool get isReady => true;

  @override
  Future<AssistantReply> answer(
    String prompt, {
    List<AssistantContextMessage> history = const <AssistantContextMessage>[],
  }) async {
    prompts.add(prompt);
    if (error != null) throw error!;
    return reply!;
  }
}
