
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Dashboard tree test', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              Container(height: 50, color: Colors.blue),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {},
                  child: Column(
                    children: [
                      Container(height: 50, color: Colors.green),
                      Expanded(
                        child: ListView(
                          children: [Text('Test Item')],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Test Item'), findsOneWidget);
  });
}

