import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

void main() {
  test('AppColors brand primary is configured', () {
    expect(AppColors.primary, isNotNull);
    expect(AppColors.background, isNotNull);
  });

  test('StatusBadge factory parses statuses correctly', () {
    final present = StatusBadge.fromString('present');
    expect(present.type, StatusType.present);

    final absent = StatusBadge.fromString('absent');
    expect(absent.type, StatusType.absent);

    final paid = StatusBadge.fromString('paid');
    expect(paid.type, StatusType.paid);
  });
}
