enum AssistantProvider { cloud, web }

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

/// Sends only the current request to public web search, never the chat history.
class AssistantRequestRouter {
  const AssistantRequestRouter();

  static const _researchTerms = <String>[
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
    'na web',
    'pesquisa ',
    'pesquisar ',
    'procura ',
    'procure ',
    'investiga ',
    'investigue ',
    'cruza ',
    'osint',
    'fontes públicas',
    'verifica na internet',
  ];

  AssistantPlan plan(AssistantRequest request) {
    final normalized = request.text.trim().toLowerCase();
    final needsResearch = _researchTerms.any(normalized.contains);

    if (request.allowWebSearch && needsResearch) {
      final originalQuery = request.text.trim();
      final searchQuery = originalQuery.replaceFirst(
        RegExp(
          r'^\s*(pesquisa na internet|procura na internet|pesquisa online|na web|pesquisa|pesquisar|procura|procure|investiga|investigue|cruza|verifica na internet)\s*[:,-]?\s*(sobre|por|de)?\s*',
          caseSensitive: false,
        ),
        '',
      ).trim();
      return AssistantPlan(
        provider: AssistantProvider.web,
        query: searchQuery.isEmpty ? originalQuery : searchQuery,
        reason: 'A pergunta pede pesquisa pública ou informação atualizada.',
      );
    }

    return AssistantPlan(
      provider: AssistantProvider.cloud,
      query: request.text.trim(),
      reason: 'A pergunta pode ser tratada diretamente pelo assistente.',
    );
  }
}
