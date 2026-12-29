import 'package:dtsretail_app/features/stock_balance/domain/stock_history.dart';
import 'package:flutter_test/flutter_test.dart';

StockLedgerLine _line(String type, String date, String warehouse, int change, {String id = 'T1', int lineNo = 1, String? at}) => (
  type: type,
  date: DateTime.parse(date),
  enteredAt: at == null ? null : DateTime.parse(at),
  documentNo: id,
  transId: id,
  lineNo: lineNo,
  warehouse: warehouse,
  change: change,
  reference: '',
  enteredBy: '',
);

void main() {
  final lines = [
    _line('RR', '2026-12-27', 'MAIN', 24, id: 'RR1'),
    _line('POS', '2026-12-29', 'BR1', -2, id: 'P2', at: '2026-12-29T14:41:00'),
    _line('ST', '2026-12-28', 'MAIN', -10, id: 'ST1', lineNo: 1),
    _line('ST', '2026-12-28', 'BR1', 10, id: 'ST1', lineNo: 2),
    _line('SO', '2026-12-24', 'MAIN', -6, id: 'SI1'),
  ];

  test('works balances back from today, newest first, per warehouse', () {
    final entries = stockEntries(lines, {'MAIN': 28, 'BR1': 14});
    expect(entries.map((e) => e.line.documentNo), ['P2', 'ST1', 'ST1', 'RR1', 'SI1']);
    expect(entries.first.after, 14);
    expect(entries.first.before, 16);
    final mainSale = entries.last;
    expect((mainSale.before, mainSale.after), (20, 14));
    expect(entries.where((e) => e.line.type == 'ST').map((e) => (e.from, e.to)).toSet(), {('MAIN', 'BR1')});
    expect(entries.first.time, DateTime.parse('2026-12-29T14:41:00'));
  });

  test('a two week timeline opens where the stock was and ends at today', () {
    final entries = stockEntries(lines, {'MAIN': 28, 'BR1': 14});
    final timeline = StockTimeline(entries: entries, onHand: 42, period: StockPeriod.twoWeeks, today: DateTime(2026, 12, 29, 9));
    expect(timeline.slots, hasLength(14));
    expect(timeline.label, '16–29 Dec');
    expect(timeline.slots.last.balance, 42);
    final total = timeline.total;
    expect((total.open, total.stockIn, total.stockOut, total.balance), (26, 34, 18, 42));
    final transferDay = timeline.slots.firstWhere((s) => s.start == DateTime(2026, 12, 28));
    expect((transferDay.stockIn, transferDay.stockOut), (10, 10));
  });

  test('all time opens at zero when the history is complete', () {
    final entries = stockEntries(lines, {'MAIN': 8, 'BR1': 8});
    final timeline = StockTimeline(entries: entries, onHand: 16, period: StockPeriod.allTime, today: DateTime(2026, 12, 29));
    expect(timeline.slots.single.label, 'Dec 2026');
    expect(timeline.slots.first.open, 0);
    expect(timeline.total.balance, 16);
  });

  test('all time shows the real opening when stock came before the records', () {
    final timeline = StockTimeline(
      entries: stockEntries([_line('POS', '2024-03-02', 'MAIN', -1)], {'MAIN': 4}),
      onHand: 4,
      period: StockPeriod.allTime,
      today: DateTime(2026, 12, 29),
    );
    expect(timeline.slots.first.label, 'Q1 2024');
    expect(timeline.slots.first.open, 5);
    expect(timeline.slots, hasLength(12));
  });

  test('three months groups by week and a document dated ahead counts today', () {
    final timeline = StockTimeline(
      entries: stockEntries([_line('PO', '2027-01-03', 'MAIN', 5)], {'MAIN': 5}),
      onHand: 5,
      period: StockPeriod.threeMonths,
      today: DateTime(2026, 12, 29),
    );
    expect(timeline.slots, hasLength(13));
    expect(timeline.slots.last.stockIn, 5);
    expect(timeline.slots.first.open, 0);
  });
}
