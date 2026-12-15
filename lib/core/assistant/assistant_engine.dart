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
  Future<AssistantReply> answer(String prompt);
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
      try {
        return await localService.answer(plan.query);
      } catch (_) {
        // If the offline model is not installed or cannot load, try the web.
        final onlineReply = await webService.answer(plan.query);
        return AssistantReply(
          text: onlineReply.text,
          sources: onlineReply.sources,
          usedFallback: true,
        );
      }
    }

    try {
      return await webService.answer(plan.query);
    } catch (_) {
      final fallback = await localService.answer(plan.query);
      return AssistantReply(
        text: fallback.text,
        sources: fallback.sources,
        usedFallback: true,
      );
    }
  }
}
