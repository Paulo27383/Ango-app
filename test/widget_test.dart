// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/main.dart';

void main() {
  testWidgets('PODOLSKY opens with its OSINT identity', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: OsintHomePage(initializeDeviceServices: false),
      ),
    );
    expect(find.text('PODOLSKY · OSINT'), findsOneWidget);
    expect(find.text('CENTRO DE INVESTIGAÇÃO DIGITAL'), findsOneWidget);
    expect(find.textContaining('Escreve um IP'), findsOneWidget);
  });
}
