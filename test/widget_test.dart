// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/main.dart';

void main() {
  testWidgets('PODOLSKY opens with its assistant identity', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AssistantHomePage(initializeDeviceServices: false),
      ),
    );
    expect(find.text('PODOLSKY'), findsOneWidget);
    expect(find.text('À tua espera'), findsOneWidget);
  });
}
