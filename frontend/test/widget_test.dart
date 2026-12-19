// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';

void main() {
  testWidgets('RoboticSurgeryApp smoke test', (WidgetTester tester) async {
    // Carica l'applicazione
    await tester.pumpWidget(const RoboticSurgeryApp());

    // Verifica che l'interfaccia iniziale contenga il titolo di Login
    expect(find.text('eHealth Portal Login'), findsOneWidget);
  });
}
