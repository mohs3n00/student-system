
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:android_app/features/teacher/screens/teacher_payments_screen.dart';

void main() {
  testWidgets('TeacherPaymentsScreen layout test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: TeacherPaymentsScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TeacherPaymentsScreen), findsOneWidget);
  });
}
