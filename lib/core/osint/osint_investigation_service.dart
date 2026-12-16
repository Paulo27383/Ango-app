import '../assistant/assistant_engine.dart';
import '../web/duckduckgo_search_service.dart';
import 'osint_query_planner.dart';

/// Performs small, sequential public-web searches for an OSINT query.
/// It does not scrape private profiles or attempt to identify people in photos.
class OsintInvestigationService {
  OsintInvestigationService(this._web);

  final DuckDuckGoSearchService _web;
  final OsintQueryPlanner _planner = const OsintQueryPlanner();

  Future<AssistantReply> investigate(String command) async {
    final separator = command.indexOf(':');
    if (separator < 0) {
      throw ArgumentError(
        'Formato: OSINT utilizador: nome, OSINT domínio: exemplo.ao '
        'ou OSINT imagem: descrição visual.',
      );
    }
    final kind = command.substring(0, separator).trim().toLowerCase();
    final subject = command.substring(separator + 1).trim();
    final plan = switch (kind) {
      'osint utilizador' || 'osint username' => _planner.username(subject),
      'osint domínio' || 'osint dominio' => _planner.domain(subject),
      'osint imagem' || 'osint image' => _planner.imageWebReferences(subject),
      _ => throw ArgumentError(
          'Tipo OSINT não reconhecido. Usa utilizador, domínio ou imagem.',
        ),
    };

    final reports = <String>[];
    final sources = <Uri>{};
    for (final query in plan.queries) {
      final result = await _web.answer(query);
      reports.add(result.text);
      sources.addAll(result.sources);
    }

    return AssistantReply(
      text: 'RELATÓRIO OSINT — ${plan.subject}\n'
          '${plan.scope}\n\n'
          'Pesquisas públicas executadas: ${plan.queries.length}. '
          'As correspondências são pistas para verificação, não prova de identidade.\n\n'
          '${reports.join('\n\n────────────────────\n\n')}',
      sources: sources.toList(growable: false),
    );
  }
}
