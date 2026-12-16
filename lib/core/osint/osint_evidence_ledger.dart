/// Structured OSINT evidence. A source match is not identity proof.
enum EvidencePolarity { supports, contradicts, contextOnly }

enum EvidenceAssessmentStatus {
  singleSource,
  multipleHosts,
  conflictingSources,
}

class OsintEvidence {
  const OsintEvidence({
    required this.id,
    required this.claimKey,
    required this.statement,
    required this.source,
    required this.collectedAt,
    required this.polarity,
    required this.limitation,
    this.observedAt,
  });

  final String id;
  final String claimKey;
  final String statement;
  final Uri source;
  final DateTime collectedAt;
  final DateTime? observedAt;
  final EvidencePolarity polarity;
  final String limitation;

  factory OsintEvidence.create({
    required String id,
    required String claimKey,
    required String statement,
    required Uri source,
    required DateTime collectedAt,
    required EvidencePolarity polarity,
    required String limitation,
    DateTime? observedAt,
  }) {
    if (id.trim().isEmpty ||
        claimKey.trim().isEmpty ||
        statement.trim().isEmpty ||
        limitation.trim().isEmpty) {
      throw ArgumentError('Identificador, alegação, descrição e limitação são obrigatórios.');
    }
    if (!['http', 'https'].contains(source.scheme) || source.host.isEmpty) {
      throw ArgumentError('A fonte deve ser um URL HTTP ou HTTPS válido.');
    }
    return OsintEvidence(
      id: id.trim(),
      claimKey: claimKey.trim().toLowerCase(),
      statement: statement.trim(),
      source: source,
      collectedAt: collectedAt.toUtc(),
      observedAt: observedAt?.toUtc(),
      polarity: polarity,
      limitation: limitation.trim(),
    );
  }
}

class OsintEvidenceAssessment {
  const OsintEvidenceAssessment({
    required this.status,
    required this.evidence,
    required this.distinctHosts,
    required this.explanation,
  });

  final EvidenceAssessmentStatus status;
  final List<OsintEvidence> evidence;
  final int distinctHosts;
  final String explanation;
}

/// Groups only explicitly matching claim keys. Different hosts are a useful
/// cross-check, not proof that sources are independent or that a claim is true.
class OsintEvidenceLedger {
  const OsintEvidenceLedger();

  OsintEvidenceAssessment assess(Iterable<OsintEvidence> items) {
    final evidence = List<OsintEvidence>.unmodifiable(items);
    if (evidence.isEmpty) {
      throw ArgumentError('É necessário pelo menos um registo de evidência.');
    }
    final keys = evidence.map((item) => item.claimKey).toSet();
    if (keys.length != 1) {
      throw ArgumentError('Avalia uma alegação de cada vez; claimKey diferentes não podem ser misturadas.');
    }

    final hosts = evidence.map((item) => item.source.host.toLowerCase()).toSet();
    final supports = evidence.any((item) => item.polarity == EvidencePolarity.supports);
    final contradicts = evidence.any((item) => item.polarity == EvidencePolarity.contradicts);

    if (supports && contradicts) {
      return OsintEvidenceAssessment(
        status: EvidenceAssessmentStatus.conflictingSources,
        evidence: evidence,
        distinctHosts: hosts.length,
        explanation: 'Existem fontes com posições contraditórias. Não concluir; verificar datas, contexto e origem.',
      );
    }
    if (evidence.every((item) => item.polarity == EvidencePolarity.contextOnly)) {
      return OsintEvidenceAssessment(
        status: hosts.length > 1 ? EvidenceAssessmentStatus.multipleHosts : EvidenceAssessmentStatus.singleSource,
        evidence: evidence,
        distinctHosts: hosts.length,
        explanation: 'Foram recolhidas referências contextuais. Não corroboram uma alegação por si só; verificar cada fonte manualmente.',
      );
    }
    if (hosts.length > 1 && evidence.length > 1) {
      return OsintEvidenceAssessment(
        status: EvidenceAssessmentStatus.multipleHosts,
        evidence: evidence,
        distinctHosts: hosts.length,
        explanation: 'A alegação aparece em vários hosts. Isto não prova independência, exactidão ou identidade.',
      );
    }
    return OsintEvidenceAssessment(
      status: EvidenceAssessmentStatus.singleSource,
      evidence: evidence,
      distinctHosts: hosts.length,
      explanation: 'Evidência insuficiente para corroborar a alegação; procurar confirmação independente.',
    );
  }
}
