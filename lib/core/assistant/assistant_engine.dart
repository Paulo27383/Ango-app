import 'assistant_request.dart';

class AssistantReply {
  const AssistantReply({
    required this.text,
    this.sources = const <Uri>[],
    this.usedFallback = false,
  });

  final String text;
  final List<Uri> sources;
  final bool usedFallback;
}

abstract interface class AssistantProviderService {
  Future<AssistantReply> answer(
    String prompt, {
    List<AssistantContextMessage> history = const <AssistantContextMessage>[],
  });
}

class AssistantEngine {
  const AssistantEngine({
    required this.router,
    required this.localService,
    required this.webService,
  });

  final AssistantRequestRouter router;
  final AssistantProviderService localService;
  final AssistantProviderService webService;

  Future<AssistantReply> respond(AssistantRequest request) async {
    final plan = router.plan(request);
    if (plan.provider == AssistantProvider.local) {
      // Never send ordinary messages online as a silent fallback.
      return localService.answer(plan.query, history: request.history);
    }

    try {
      return await webService.answer(plan.query);
    } catch (webError) {
      try {
        final fallback = await localService.answer(
          plan.query,
          history: request.history,
        );
        return AssistantReply(
          text: fallback.text,
          sources: fallback.sources,
          usedFallback: true,
        );
      } catch (_) {
        // Preserve the useful reason, such as a missing Internet connection.
        throw webError;
      }
    }
  }
}
