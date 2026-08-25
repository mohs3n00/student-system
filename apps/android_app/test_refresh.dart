
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('RefreshIndicator with Column child', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RefreshIndicator(
            onRefresh: () async {},
            child: Column(
              children: [
                Expanded(child: ListView(children: [Text('Test')])),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byType(ListView), findsOneWidget);
    expect(find.text('Test'), findsOneWidget);
  });
}

