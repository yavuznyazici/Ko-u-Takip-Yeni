import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Flutter temel widget testi çalışıyor', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: Text('Koşu Takip')),
        ),
      ),
    );

    expect(find.text('Koşu Takip'), findsOneWidget);
  });
}
