import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/osint/osint_evidence_ledger.dart';

OsintEvidence evidence({
  required String id,
  required String host,
  EvidencePolarity polarity = EvidencePolarity.supports,
}) =>
    OsintEvidence.create(
      id: id,
      claimKey: 'domain:example.ao:status',
      statement: 'O domínio apresenta estado activo.',
      source: Uri.https(host, '/lookup'),
      collectedAt: DateTime.utc(2026, 12, 16),
      polarity: polarity,
      limitation: 'Registo público pode estar desactualizado.',
    );

void main() {
  const ledger = OsintEvidenceLedger();

  test('single host is not presented as corroboration', () {
    final result = ledger.assess([evidence(id: 'a', host: 'rdap.example')]);
    expect(result.status, EvidenceAssessmentStatus.singleSource);
    expect(result.distinctHosts, 1);
    expect(result.explanation, contains('insuficiente'));
  });

  test('multiple hosts are described cautiously, not as proof', () {
    final result = ledger.assess([
      evidence(id: 'a', host: 'rdap.example'),
      evidence(id: 'b', host: 'registry.example'),
    ]);
    expect(result.status, EvidenceAssessmentStatus.multipleHosts);
    expect(result.distinctHosts, 2);
    expect(result.explanation, contains('não prova'));
  });

  test('contradictory evidence is flagged instead of averaged', () {
    final result = ledger.assess([
      evidence(id: 'a', host: 'one.example'),
      evidence(
        id: 'b',
        host: 'two.example',
        polarity: EvidencePolarity.contradicts,
      ),
    ]);
    expect(result.status, EvidenceAssessmentStatus.conflictingSources);
    expect(result.explanation, contains('contraditórias'));
  });

  test('context-only search results are not described as corroboration', () {
    final result = ledger.assess([
      OsintEvidence.create(
        id: 'a', claimKey: 'search:handle', statement: 'Search result',
        source: Uri.https('one.example', '/'),
        collectedAt: DateTime.utc(2026, 12, 16),
        polarity: EvidencePolarity.contextOnly,
        limitation: 'Search indexing is incomplete.',
      ),
      OsintEvidence.create(
        id: 'b', claimKey: 'search:handle', statement: 'Search result',
        source: Uri.https('two.example', '/'),
        collectedAt: DateTime.utc(2026, 12, 16),
        polarity: EvidencePolarity.contextOnly,
        limitation: 'Search indexing is incomplete.',
      ),
    ]);
    expect(result.explanation, contains('não corroboram'));
  });

  test('context-only search results are not described as corroboration', () {
    final result = ledger.assess([
      OsintEvidence.create(
        id: 'a', claimKey: 'search:handle', statement: 'Search result',
        source: Uri.https('one.example', '/'),
        collectedAt: DateTime.utc(2026, 12, 16),
        polarity: EvidencePolarity.contextOnly,
        limitation: 'Search indexing is incomplete.',
      ),
      OsintEvidence.create(
        id: 'b', claimKey: 'search:handle', statement: 'Search result',
        source: Uri.https('two.example', '/'),
        collectedAt: DateTime.utc(2026, 12, 16),
        polarity: EvidencePolarity.contextOnly,
        limitation: 'Search indexing is incomplete.',
      ),
    ]);
    expect(result.explanation, contains('não corroboram'));
  });

  test('does not mix different claims in one assessment', () {
    final first = evidence(id: 'a', host: 'one.example');
    final second = OsintEvidence.create(
      id: 'b',
      claimKey: 'domain:example.ao:owner',
      statement: 'Proprietário registado.',
      source: Uri.https('two.example', '/lookup'),
      collectedAt: DateTime.utc(2026, 12, 16),
      polarity: EvidencePolarity.supports,
      limitation: 'Dados podem estar desactualizados.',
    );
    expect(() => ledger.assess([first, second]), throwsArgumentError);
  });

  test('rejects insecure or malformed source URLs', () {
    expect(
      () => OsintEvidence.create(
        id: 'a',
        claimKey: 'claim',
        statement: 'Observed',
        source: Uri.parse('javascript:alert(1)'),
        collectedAt: DateTime.utc(2026),
        polarity: EvidencePolarity.supports,
        limitation: 'Not verified',
      ),
      throwsArgumentError,
    );
  });
}
