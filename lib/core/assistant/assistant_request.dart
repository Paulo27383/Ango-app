enum AssistantProvider { local, web }

class AssistantContextMessage {
  const AssistantContextMessage({
    required this.role,
    required this.content,
  });

  final String role;
  final String content;
}

class AssistantRequest {
  const AssistantRequest({
    required this.text,
    this.allowWebSearch = true,
    this.history = const <AssistantContextMessage>[],
  });

  final String text;
  final bool allowWebSearch;
  final List<AssistantContextMessage> history;
}

class AssistantPlan {
  const AssistantPlan({
    required this.provider,
    required this.query,
    required this.reason,
  });

  final AssistantProvider provider;
  final String query;
  final String reason;
}

/// Selects the smallest data path: only the user's current question is sent
/// to web search, never the full conversation or local memory.
class AssistantRequestRouter {
  const AssistantRequestRouter();

  static const _freshnessTerms = <String>[
    'hoje',
    'agora',
    'atual',
    'atualmente',
    'últimas notícias',
    'notícias de hoje',
    'preço atual',
    'cotação',
    'taxa de câmbio',
    'resultado ao vivo',
    'quem é o atual',
    'versão mais recente',
    'pesquisa na internet',
    'procura na internet',
    'pesquisa online',
    'na web',\n    'pesquisa ',\n    'pesquisar ',\n    'procura ',\n    'procure ',\n    'investiga ',\n    'investigue ',\n    'cruza ',\n    'osint',\n    'fontes públicas',\n    'verifica na internet',
  ];

  AssistantPlan plan(AssistantRequest request) {
    final normalized = request.text.trim().toLowerCase();
    final needsFreshInformation =
        _freshnessTerms.any(normalized.contains);

    if (request.allowWebSearch && needsFreshInformation) {
      final originalQuery = request.text.trim();
      final searchQuery = originalQuery.replaceFirst(
        RegExp(
          r'^\s*(pesquisa na internet|procura na internet|pesquisa online|na web)\s*[:,-]?\s*(sobre|por|de)?\s*',
          caseSensitive: false,
        ),
        '',
      ).trim();
      return AssistantPlan(
        provider: AssistantProvider.web,
        query: searchQuery.isEmpty ? originalQuery : searchQuery,
        reason: 'A pergunta depende de informação atualizada.',
      );
    }

    return AssistantPlan(
      provider: AssistantProvider.local,
      query: request.text.trim(),
      reason: 'A pergunta pode ser tratada localmente.',
    );
  }
}
