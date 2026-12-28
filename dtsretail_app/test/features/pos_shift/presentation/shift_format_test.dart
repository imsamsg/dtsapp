import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/features/pos_shift/presentation/shift_format.dart';

void main() {
  test('a date range names the month and year once when it can', () {
    expect(formatDateRange(DateTime(2026, 12, 22), DateTime(2026, 12, 28)), '22–28 Dec 2026');
    expect(formatDateRange(DateTime(2026, 12, 28), DateTime(2026, 12, 28)), '28 Dec 2026');
    expect(formatDateRange(DateTime(2026, 11, 29), DateTime(2026, 12, 5)), '29 Nov – 5 Dec 2026');
    expect(formatDateRange(DateTime(2026, 12, 29), DateTime(2027, 1, 4)), '29 Dec 2026 – 4 Jan 2027');
  });

  test('a day heading says today or yesterday, across a month end too', () {
    final now = DateTime(2027, 1, 1, 9);
    expect(formatDayHeading(DateTime(2027, 1, 1, 23), now: now), 'Today');
    expect(formatDayHeading(DateTime(2026, 12, 31, 1), now: now), 'Yesterday');
    expect(formatDayHeading(DateTime(2026, 12, 30), now: now), contains('30 Dec 2026'));
  });

  test('a server time is readable, and other text is left alone', () {
    expect(formatStamp('2026-12-28T16:20:00'), '28 Dec 2026, 4:20 PM');
    expect(formatStamp('2026-12-28'), '28 Dec 2026');
    expect(formatStamp('soon'), 'soon');
  });
}
