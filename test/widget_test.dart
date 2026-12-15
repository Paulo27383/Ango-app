import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/main.dart';

void main() {
  testWidgets('PODOLSKY opens with its assistant identity', (tester) async {
    await tester.pumpWidget(const PodolskyApp());
    expect(find.text('PODOLSKY'), findsOneWidget);
    expect(find.text('À tua espera'), findsOneWidget);
  });
}
