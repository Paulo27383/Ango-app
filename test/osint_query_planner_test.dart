import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/osint/osint_query_planner.dart';

void main() {
  const planner = OsintQueryPlanner();

  test('creates public platform searches for a username', () {
    final plan = planner.username('@sample_handle');
    expect(plan.subject, 'sample_handle');
    expect(plan.queries, hasLength(4));
    expect(plan.queries.join(' '), contains('instagram.com'));
    expect(plan.queries.join(' '), contains('tiktok.com'));
    expect(plan.queries.join(' '), contains('linkedin.com'));
    expect(plan.queries.join(' '), contains('reddit.com'));
    expect(() => planner.username('nome com espaços'), throwsArgumentError);
    expect(() => planner.username(''), throwsArgumentError);
    expect(plan.scope, contains('não provam identidade'));
  });

  test('validates domains before preparing public searches', () {
    expect(() => planner.domain('not-a-domain'), throwsArgumentError);
    expect(planner.domain('https://example.ao/path').subject, 'example.ao');
  });

  test('validates public IP addresses before preparing lookups', () {
    expect(planner.ipAddress('8.8.8.8').subject, '8.8.8.8');
    expect(planner.ipAddress('2001:4860:4860::8888').subject, '2001:4860:4860::8888');
    expect(() => planner.ipAddress('not-an-ip'), throwsArgumentError);
  });

  test('builds bounded free-text public-source searches', () {
    final plan = planner.publicSearch('investigação digital Angola');
    expect(plan.subject, 'investigação digital Angola');
    expect(plan.queries, hasLength(2));
    expect(plan.scope, contains('páginas públicas'));
    expect(() => planner.publicSearch(''), throwsArgumentError);
    expect(() => planner.publicSearch('x' * 181), throwsArgumentError);
  });

  test('image description search does not claim face identification', () {
    final plan = planner.imageWebReferences('edifício azul com torre');
    expect(plan.queries, isNotEmpty);
    expect(plan.scope, contains('Não identifica uma pessoa'));
  });
}
