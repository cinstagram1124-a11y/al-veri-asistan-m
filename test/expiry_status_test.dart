import 'package:flutter_test/flutter_test.dart';
import 'package:ev_asistanim/utils/expiry_status.dart';

void main() {
  final today = DateTime(2026, 12, 20);

  test('classifies dates at the warning-window boundaries', () {
    expect(assessExpiry('2026-12-19', today: today).status, ExpiryStatus.expired);
    expect(assessExpiry('2026-12-20', today: today).status, ExpiryStatus.dueSoon);
    expect(assessExpiry('2026-12-27', today: today).status, ExpiryStatus.dueSoon);
    expect(assessExpiry('2026-12-28', today: today).status, ExpiryStatus.safe);
  });

  test('rejects malformed and impossible calendar dates as unknown', () {
    expect(assessExpiry(null, today: today).status, ExpiryStatus.unknown);
    expect(assessExpiry('2026-2-01', today: today).status, ExpiryStatus.unknown);
    expect(assessExpiry('2026-02-30', today: today).status, ExpiryStatus.unknown);
  });

  test('supports a configurable warning window', () {
    expect(assessExpiry('2026-12-24', today: today, warningDays: 3).status,
      ExpiryStatus.safe);
  });
}
