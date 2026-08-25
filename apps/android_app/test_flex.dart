
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Flex unbounded height test', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              Expanded(child: Container(color: Colors.red)),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(Expanded), findsOneWidget);
  });
}

