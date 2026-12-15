import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/assistant/assistant_engine.dart';
import 'package:podolsky/core/assistant/assistant_request.dart';

class _FakeService implements AssistantProviderService {
  _FakeService(this.reply, {this.shouldFail = false});

  final AssistantReply reply;
  final bool shouldFail;
  String? receivedPrompt;

  @override
  Future<AssistantReply> answer(
    String prompt, {
    List<AssistantContextMessage> history = const <AssistantContextMessage>[],
  }) async {
    receivedPrompt = prompt;
    if (shouldFail) throw StateError('service unavailable');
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
    expect(local.receivedPrompt, isNull);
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

  test('preserves Wi-Fi block when local model is unavailable', () async {
    final local = _FakeService(
      const AssistantReply(text: ''),
      shouldFail: true,
    );
    final web = _FakeService(
      const AssistantReply(text: ''),
      shouldFail: true,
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
          contains('Wi-Fi'),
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
