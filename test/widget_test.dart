// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/main.dart';

void main() {
  testWidgets('PODOLSKY opens the OSINT investigation dashboard', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: OsintHomePage(initializeDeviceServices: false),
      ),
    );
    expect(find.text('PODOLSKY'), findsOneWidget);
    expect(find.text('PAINEL DE INVESTIGAÇÃO'), findsOneWidget);
    expect(find.text('Investigar. Verificar. Documentar.'), findsOneWidget);
    expect(find.text('TIPO DE INVESTIGAÇÃO'), findsOneWidget);
    expect(find.text('Nenhuma investigação iniciada'), findsOneWidget);
    expect(find.text('CENTRO DE INVESTIGAÇÃO DIGITAL'), findsNothing);
  });
}
