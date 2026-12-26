import 'package:dtsretail_app/features/notifications/domain/app_notification.dart';
import 'package:dtsretail_app/features/notifications/presentation/widgets/notification_card.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _row({Object? data, String? docKey, String type = shiftClosed}) => {
  'id': 7,
  'type': type,
  'title': 'Shift closed',
  'message': 'Closed.',
  'docKey': docKey,
  'read': false,
  'createdAt': '2026-12-26T13:02:11',
  'data': data,
};

void main() {
  test('the stored time is read as UTC', () {
    final item = AppNotification.fromJson(_row(type: 'STOCK_LOW'));
    expect(item.happenedAt!.toUtc(), DateTime.utc(2026, 12, 26, 13, 2, 11));
    expect(item.data, isEmpty);
    expect(item.shift, isNull);
  });

  test("the event's own time wins over the server clock", () {
    final item = AppNotification.fromJson(_row(data: {'closedAt': '2026-12-26T21:05:00+08:00'}));
    expect(item.happenedAt!.toUtc(), DateTime.utc(2026, 12, 26, 13, 5));
  });

  test('half a cent is balanced', () {
    double? variance(Object? value) => AppNotification.fromJson(_row(data: {'variance': value})).variance;
    expect(variance(.004), 0);
    expect(variance(-.01), -.01);
    expect(variance(null), isNull);
  });

  test('a shift is named by the push data, where every value is text', () {
    final shift = ShiftReference.fromEvent({
      'companyId': 'BAS',
      'branchId': 'B1',
      'terminalId': 'T01',
      'shiftNo': '2026120014',
      // Still the 25th in UTC. The till wrote the 26th.
      'openedAt': '2026-12-26T00:30:00+08:00',
    })!;
    expect(shift.shiftNo, '2026120014');
    expect(shift.from, DateTime(2026, 12, 25));
    expect(shift.to, DateTime(2026, 12, 27));
    expect(ShiftReference.fromQuery(Uri.parse(shift.location).queryParameters), shift);
  });

  test('a shift is named by the document key when the figures leave it out', () {
    final shift = AppNotification.fromJson(
      _row(docKey: 'BAS:B1:T01:14', data: {'closedAt': '2026-12-26T21:05:00+08:00'}),
    ).shift!;
    expect((shift.companyId, shift.branchId, shift.terminalId, shift.shiftNo), ('BAS', 'B1', 'T01', '14'));
    expect(shift.from, DateTime(2026, 12, 19));
    expect(ShiftReference.fromEvent(const {'shiftNo': '14'}), isNull);
  });

  test('times read as today, yesterday or a date', () {
    final now = DateTime(2027, 1, 1, 9);
    expect(formatNotificationTime(DateTime(2027, 1, 1, 8, 5), now: now), 'Today, 8:05 AM');
    expect(formatNotificationTime(DateTime(2026, 12, 31, 21, 2), now: now), 'Yesterday, 9:02 PM');
    expect(formatNotificationTime(DateTime(2026, 12, 24, 21, 2), now: now), '24 Dec 2026, 9:02 PM');
  });
}
