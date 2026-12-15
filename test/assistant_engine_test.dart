import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/assistant/assistant_engine.dart';
import 'package:podolsky/core/assistant/assistant_request.dart';

class _FakeService implements AssistantProviderService {
  _FakeService(
    this.reply, {
    this.shouldFail = false,
    this.errorMessage = 'service unavailable',
  });

  final AssistantReply reply;
  final bool shouldFail;
  final String errorMessage;
  @override
  bool isReady = false;
  String? receivedPrompt;
  List<AssistantContextMessage> receivedHistory = const [];

  @override
  Future<AssistantReply> answer(
    String prompt, {
    List<AssistantContextMessage> history = const <AssistantContextMessage>[],
  }) async {
    receivedPrompt = prompt;
    receivedHistory = history;
    if (shouldFail) throw StateError(errorMessage);
    return reply;
  }
}

void main() {
  test('uses web for fresh questions and returns its answer', () async {
    final local = _FakeService(const AssistantReply(text: 'local'));
    final web = _FakeService(const AssistantReply(text: 'web answer'));

    final engine = AssistantEngine(
      router: const AssistantRequestRouter(),
      localService: local,
      webService: web,
    );

    final reply = await engine.respond(
      const AssistantRequest(text: 'Quais são as notícias de hoje?'),
    );

    expect(reply.text, 'web answer');
    expect(web.receivedPrompt, 'Quais são as notícias de hoje?');
    expect(web.receivedHistory, isEmpty);
    expect(local.receivedPrompt, isNull);
  });

  test('summarizes web results locally and preserves their source links', () async {
    final source = Uri.https('example.com', '/current');
    final local = _FakeService(
      const AssistantReply(text: 'Resumo fundamentado nos resultados.'),
    )..isReady = true;
    final web = _FakeService(
      AssistantReply(
        text: 'Resultado 1: informação atual.',
        sources: [source],
      ),
    );

    final engine = AssistantEngine(
      router: const AssistantRequestRouter(),
      localService: local,
      webService: web,
    );

    final reply = await engine.respond(
      const AssistantRequest(text: 'Quais são as notícias de hoje?'),
    );

    expect(reply.text, 'Resumo fundamentado nos resultados.');
    expect(reply.sources, [source]);
    expect(local.receivedPrompt, contains('Resultado 1'));
    expect(web.receivedPrompt, 'Quais são as notícias de hoje?');
    expect(web.receivedHistory, isEmpty);
  });

  test('passes recent conversation context to the local provider', () async {
    final local = _FakeService(const AssistantReply(text: 'local answer'));
    final web = _FakeService(const AssistantReply(text: 'web answer'));

    final engine = AssistantEngine(
      router: const AssistantRequestRouter(),
      localService: local,
      webService: web,
    );

    await engine.respond(
      const AssistantRequest(
        text: 'E qual é a próxima etapa?',
        history: [
          AssistantContextMessage(role: 'user', content: 'Estou a aprender Flutter.'),
          AssistantContextMessage(role: 'assistant', content: 'Vamos estudar widgets.'),
        ],
      ),
    );

    expect(local.receivedHistory, hasLength(2));
    expect(local.receivedHistory.last.content, 'Vamos estudar widgets.');
    expect(web.receivedPrompt, isNull);
  });

  test('does not silently send a normal prompt online when local fails', () async {
    final local = _FakeService(
      const AssistantReply(text: ''),
      shouldFail: true,
    );
    final web = _FakeService(const AssistantReply(text: 'online'));

    final engine = AssistantEngine(
      router: const AssistantRequestRouter(),
      localService: local,
      webService: web,
    );

    await expectLater(
      engine.respond(const AssistantRequest(text: 'Explica programação.')),
      throwsA(isA<StateError>()),
    );
    expect(web.receivedPrompt, isNull);
  });

  test('preserves no-Internet error when local model is unavailable', () async {
    final local = _FakeService(
      const AssistantReply(text: ''),
      shouldFail: true,
    );
    final web = _FakeService(
      const AssistantReply(text: ''),
      shouldFail: true,
      errorMessage: 'Sem ligação à Internet',
    );

    final engine = AssistantEngine(
      router: const AssistantRequestRouter(),
      localService: local,
      webService: web,
    );

    await expectLater(
      engine.respond(
        const AssistantRequest(text: 'Pesquisa na internet sobre Angola'),
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('Internet'),
        ),
      ),
    );
  });

  test('falls back to local service when web is unavailable', () async {
    final local = _FakeService(const AssistantReply(text: 'offline answer'));
    final web = _FakeService(
      const AssistantReply(text: ''),
      shouldFail: true,
    );

    final engine = AssistantEngine(
      router: const AssistantRequestRouter(),
      localService: local,
      webService: web,
    );

    final reply = await engine.respond(
      const AssistantRequest(text: 'Informação atual de hoje'),
    );

    expect(reply.text, 'offline answer');
    expect(reply.usedFallback, isTrue);
  });
}
