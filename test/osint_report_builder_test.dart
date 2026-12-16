import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/osint/osint_report_builder.dart';

void main() {
  const builder = OsintReportBuilder();

  test('builds a dated report with deduplicated sources and evidence limits', () {
    final now = DateTime.utc(2026, 12, 17, 10);
    final source = Uri.https('rdap.org', '/domain/example.com');
    final report = builder.build([
      OsintReportEntry(
        title: 'Domínio example.com',
        kind: 'technical',
        content: 'Estado: active',
        observedAt: now,
        sources: [source],
      ),
      OsintReportEntry(
        title: 'Username @example',
        kind: 'search',
        content: 'Foram encontrados resultados indexados.',
        observedAt: now,
        sources: [source, Uri.https('duckduckgo.com', '/')],
      ),
    ], generatedAt: now);

    expect(report.text, contains('RELATÓRIO OSINT CONSOLIDADO'));
    expect(report.text, contains('Evidência técnica direta'));
    expect(report.text, contains('confiança baixa'));
    expect(report.text, contains('identidade de pessoas'));
    expect(report.text, contains('Registos incluídos: 2'));
    expect(report.sources, hasLength(2));
  });

  test('returns a useful instruction when no OSINT results exist', () {
    final report = builder.build(const []);
    expect(report.text, contains('Ainda não existem resultados OSINT'));
    expect(report.sources, isEmpty);
  });
}
