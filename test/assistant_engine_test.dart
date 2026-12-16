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
    final remote = _FakeService(const AssistantReply(text: 'search result'));
    final web = _FakeService(const AssistantReply(text: 'web answer'));

    final engine = AssistantEngine(
      router: const AssistantRequestRouter(),
      remoteService: remote,
      webService: web,
    );

    final reply = await engine.respond(
      const AssistantRequest(text: 'Quais são as notícias de hoje?'),
    );

    expect(reply.text, 'web answer');
    expect(web.receivedPrompt, 'Quais são as notícias de hoje?');
    expect(web.receivedHistory, isEmpty);
    expect(remote.receivedPrompt, isNull);
  });

  test('summarizes web results with the remote model and preserves their source links', () async {
    final source = Uri.https('example.com', '/current');
    final remote = _FakeService(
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
      remoteService: remote,
      webService: web,
    );

    final reply = await engine.respond(
      const AssistantRequest(text: 'Quais são as notícias de hoje?'),
    );

    expect(reply.text, 'Resumo fundamentado nos resultados.');
    expect(reply.sources, [source]);
    expect(remote.receivedPrompt, contains('Resultado 1'));
    expect(remote.receivedHistory, isEmpty);
    expect(web.receivedPrompt, 'Quais são as notícias de hoje?');
    expect(web.receivedHistory, isEmpty);
  });

  test('passes recent conversation context to the remote provider', () async {
    final remote = _FakeService(const AssistantReply(text: 'remote answer'));
    final web = _FakeService(const AssistantReply(text: 'web answer'));

    final engine = AssistantEngine(
      router: const AssistantRequestRouter(),
      remoteService: remote,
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

    expect(remote.receivedHistory, hasLength(2));
    expect(remote.receivedHistory.last.content, 'Vamos estudar widgets.');
    expect(web.receivedPrompt, isNull);
  });

  test('sends approved memory only to the remote provider for a normal prompt', () async {
    final remote = _FakeService(const AssistantReply(text: 'personalized answer'));
    final web = _FakeService(const AssistantReply(text: 'web answer'));
    final engine = AssistantEngine(
      router: const AssistantRequestRouter(),
      remoteService: remote,
      webService: web,
    );

    await engine.respond(
      const AssistantRequest(
        text: 'Que plano devo seguir?',
        approvedMemory: ['Prefiro estudar Flutter no telemóvel.'],
      ),
    );

    expect(remote.receivedPrompt, contains('Prefiro estudar Flutter no telemóvel.'));
    expect(remote.receivedPrompt, contains('Que plano devo seguir?'));
    expect(web.receivedPrompt, isNull);
  });

  test('does not send approved memory to web search or web-result synthesis', () async {
    final remote = _FakeService(
      const AssistantReply(text: 'resumo'),
    )..isReady = true;
    final web = _FakeService(
      const AssistantReply(text: 'resultado público'),
    );
    final engine = AssistantEngine(
      router: const AssistantRequestRouter(),
      remoteService: remote,
      webService: web,
    );

    await engine.respond(
      const AssistantRequest(
        text: 'Pesquisa na internet sobre notícias de hoje',
        approvedMemory: ['Informação pessoal aprovada'],
      ),
    );

    expect(web.receivedPrompt, 'notícias de hoje');
    expect(web.receivedPrompt, isNot(contains('Informação pessoal aprovada')));
    expect(remote.receivedPrompt, contains('resultado público'));
    expect(remote.receivedPrompt, isNot(contains('Informação pessoal aprovada')));
  });

  test('uses the configured remote provider for a normal prompt', () async {
    final remote = _FakeService(
      const AssistantReply(text: ''),
      shouldFail: true,
    );
    final web = _FakeService(const AssistantReply(text: 'online'));

    final engine = AssistantEngine(
      router: const AssistantRequestRouter(),
      remoteService: remote,
      webService: web,
    );

    await expectLater(
      engine.respond(const AssistantRequest(text: 'Explica programação.')),
      throwsA(isA<StateError>()),
    );
    expect(web.receivedPrompt, isNull);
  });

  test('preserves no-Internet error when remote model is unavailable', () async {
    final remote = _FakeService(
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
      remoteService: remote,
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

  test('falls back to remote service when web is unavailable', () async {
    final remote = _FakeService(const AssistantReply(text: 'remote fallback answer'));
    final web = _FakeService(
      const AssistantReply(text: ''),
      shouldFail: true,
    );

    final engine = AssistantEngine(
      router: const AssistantRequestRouter(),
      remoteService: remote,
      webService: web,
    );

    final reply = await engine.respond(
      const AssistantRequest(text: 'Informação atual de hoje'),
    );

    expect(reply.text, 'remote fallback answer');
    expect(reply.usedFallback, isTrue);
  });
}
