
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('TextField in Scaffold body', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TextField(),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(TextField), findsOneWidget);
  });
}

