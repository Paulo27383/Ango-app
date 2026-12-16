import '../assistant/assistant_engine.dart';

/// A bounded, local aggregation of public OSINT results already collected
/// during this conversation. It does not perform additional lookups.
class OsintReportEntry {
  const OsintReportEntry({
    required this.title,
    required this.kind,
    required this.content,
    required this.observedAt,
    this.sources = const <Uri>[],
  });

  final String title;
  final String kind;
  final String content;
  final DateTime observedAt;
  final List<Uri> sources;
}

class OsintReportBuilder {
  const OsintReportBuilder();

  AssistantReply build(
    List<OsintReportEntry> entries, {
    DateTime? generatedAt,
  }) {
    final timestamp = (generatedAt ?? DateTime.now()).toUtc();
    if (entries.isEmpty) {
      return const AssistantReply(
        text: 'Ainda não existem resultados OSINT nesta conversa para consolidar. '
            'Faz primeiro uma consulta pública de domínio, IP ou nome de utilizador.',
      );
    }

    final sorted = [...entries]
      ..sort((a, b) => a.observedAt.compareTo(b.observedAt));
    final sources = <Uri>[];
    final seen = <String>{};
    for (final entry in sorted) {
      for (final source in entry.sources) {
        if (seen.add(source.toString())) sources.add(source);
      }
    }

    final lines = <String>[
      'RELATÓRIO OSINT CONSOLIDADO',
      'Gerado em: ${timestamp.toIso8601String()}',
      'Registos incluídos: ${sorted.length}',
      '',
      'EVIDÊNCIAS E OBSERVAÇÕES',
    ];

    for (var i = 0; i < sorted.length; i++) {
      final entry = sorted[i];
      final evidenceLabel = switch (entry.kind) {
        'technical' => 'Evidência técnica direta — confiança alta apenas no conteúdo do registo consultado',
        'search' => 'Indício de pesquisa pública — confiança baixa até verificação manual',
        _ => 'Observação não classificada — requer validação',
      };
      lines.add('');
      lines.add('${i + 1}. ${entry.title}');
      lines.add('Tipo: ${entry.kind}');
      lines.add('Observado em: ${entry.observedAt.toUtc().toIso8601String()}');
      lines.add('Avaliação: $evidenceLabel');
      lines.add(entry.content.trim());
      if (entry.sources.isEmpty) {
        lines.add('Fontes: nenhuma fonte anexada ao registo.');
      } else {
        lines.add('Fontes: ${entry.sources.map((uri) => uri.host).toSet().join(', ')}');
      }
    }

    lines.addAll([
      '',
      'FONTES ÚNICAS',
    ]);
    if (sources.isEmpty) {
      lines.add('Nenhuma fonte externa foi anexada aos registos.');
    } else {
      for (var i = 0; i < sources.length; i++) {
        lines.add('[${i + 1}] ${sources[i]}');
      }
    }
    lines.addAll([
      '',
      'LIMITES E CONCLUSÕES',
      '- A confiança indicada aplica-se ao tipo de evidência, não à identidade de pessoas ou à propriedade de contas/domínios.',
      '- Resultados de pesquisa por username podem corresponder a pessoas diferentes; confirma cada página manualmente.',
      '- Dados DNS, RDAP, ASN e certificados descrevem registos técnicos públicos, não a localização física nem a intenção de alguém.',
      '- Não foi feita pesquisa em contas privadas, autenticação em plataformas, nem verificação por reconhecimento facial.',
      '- Este relatório consolida apenas resultados já presentes nesta conversa; não representa uma nova consulta em tempo real.',
    ]);

    return AssistantReply(text: lines.join('\n'), sources: sources);
  }
}
