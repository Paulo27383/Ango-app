import 'osint_result.dart';
import '../web/duckduckgo_search_service.dart';
import 'osint_query_planner.dart';
import 'osint_evidence_ledger.dart';
import 'osint_technical_service.dart';

/// Performs small, sequential public-web searches for an OSINT query.
/// It does not scrape private profiles or attempt to identify people in photos.
class OsintInvestigationService {
  OsintInvestigationService(this._web, {OsintTechnicalService? technical})
      : _technical = technical ?? OsintTechnicalService();

  final DuckDuckGoSearchService _web;
  final OsintTechnicalService _technical;
  final OsintQueryPlanner _planner = const OsintQueryPlanner();
  final OsintEvidenceLedger _ledger = const OsintEvidenceLedger();

  Future<AssistantReply> investigate(String command) async {
    final separator = command.indexOf(':');
    if (separator < 0) {
      throw ArgumentError(
        'Formato: OSINT utilizador: nome, OSINT domínio: exemplo.ao, '
        'OSINT IP: 8.8.8.8 ou OSINT imagem: descrição visual.',
      );
    }
    final kind = command.substring(0, separator).trim().toLowerCase();
    final subject = command.substring(separator + 1).trim();
    final plan = switch (kind) {
      'osint utilizador' || 'osint username' => _planner.username(subject),
      'osint domínio' || 'osint dominio' => _planner.domain(subject),
      'osint ip' => _planner.ipAddress(subject),
      'osint imagem' || 'osint image' => _planner.imageWebReferences(subject),
      'osint pesquisa' || 'osint search' => _planner.publicSearch(subject),
      _ => throw ArgumentError(
          'Tipo OSINT não reconhecido. Usa utilizador, domínio, IP, imagem ou pesquisa.',
        ),
    };

    final reports = <String>[];
    final sources = <Uri>{};
    for (final query in plan.queries) {
      try {
        final result = await _web.answer(query);
        reports.add(result.text);
        sources.addAll(result.sources);
      } catch (error) {
        reports.add('Pesquisa Web não concluída: $error');
      }
    }
    if (kind == 'osint ip') {
      reports.add('ANÁLISE TÉCNICA PÚBLICA\n${await _technical.inspectIp(plan.subject)}');
      sources.add(Uri.https('rdap.org', '/ip/${plan.subject}'));
    }
    if (kind == 'osint domínio' || kind == 'osint dominio') {
      reports.add('ANÁLISE TÉCNICA PÚBLICA\n${await _technical.inspectDomain(plan.subject)}');
      sources.add(Uri.https('rdap.org', '/domain/${plan.subject}'));
      sources.add(Uri.https('crt.sh', '/', {'q': '%.${plan.subject}', 'output': 'json'}));
      for (final type in ['A', 'AAAA', 'MX', 'NS']) {
        sources.add(Uri.https('cloudflare-dns.com', '/dns-query', {'name': plan.subject, 'type': type}));
      }
    }

    final collectedAtDate = DateTime.now().toUtc();
    final evidence = sources.toList(growable: false).asMap().entries.map((entry) {
      return OsintEvidence.create(
        id: 'osint-${collectedAtDate.microsecondsSinceEpoch}-${entry.key}',
        claimKey: 'search-context:$kind:${plan.subject.toLowerCase()}',
        statement: 'Referência pública recolhida durante a pesquisa de "${plan.subject}".',
        source: entry.value,
        collectedAt: collectedAtDate,
        polarity: EvidencePolarity.contextOnly,
        limitation: 'A presença desta URL não confirma uma alegação nem a identidade de qualquer pessoa.',
      );
    }).toList(growable: false);
    var evidenceReport = 'LIVRO DE EVIDÊNCIAS\nNenhuma fonte pública utilizável foi recolhida.';
    if (evidence.isNotEmpty) {
      final assessment = _ledger.assess(evidence);
      evidenceReport = 'LIVRO DE EVIDÊNCIAS\n'
          'Referências registadas: ${assessment.evidence.length}\n'
          'Hosts distintos: ${assessment.distinctHosts}\n'
          'Avaliação: ${assessment.explanation}\n'
          '${evidence.map((item) => '- ${item.source.host}: ${item.source}').join('\n')}';
    }
    final collectedAt = collectedAtDate.toIso8601String();
    return AssistantReply(
      text: 'RELATÓRIO OSINT — ${plan.subject}\n'
          'Recolhido em (UTC): $collectedAt\n'
          'Método: pesquisa Web pública; para IPs, RDAP; para domínios, RDAP, DNS e certificados públicos.\n'
          '${plan.scope}\n\n'
          'Pesquisas públicas executadas: ${plan.queries.length}. '
          'Confiança inicial: baixa até confirmação independente em fontes distintas. '
          'Uma correspondência de nome não prova identidade.\n\n'
          '${reports.join('\n\n────────────────────\n\n')}\n\n'
          '$evidenceReport',
      sources: sources.toList(growable: false),
    );
  }

  void dispose() => _technical.dispose();
}
