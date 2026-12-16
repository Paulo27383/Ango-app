import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/osint/osint_query_planner.dart';

void main() {
  const planner = OsintQueryPlanner();

  test('creates public platform searches for a username', () {
    final plan = planner.username('@sample_handle');
    expect(plan.subject, 'sample_handle');
    expect(plan.queries, hasLength(3));
    expect(plan.queries.join(' '), contains('instagram.com'));
    expect(plan.scope, contains('não provam identidade'));
  });

  test('validates domains before preparing public searches', () {
    expect(() => planner.domain('not-a-domain'), throwsArgumentError);
    expect(planner.domain('https://example.ao/path').subject, 'example.ao');
  });

  test('image description search does not claim face identification', () {
    final plan = planner.imageWebReferences('edifício azul com torre');
    expect(plan.queries, isNotEmpty);
    expect(plan.scope, contains('Não identifica uma pessoa'));
  });
}
