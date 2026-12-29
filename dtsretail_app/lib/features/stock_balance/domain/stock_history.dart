/// The kinds of document the transaction list can be narrowed to.
enum StockEntryGroup {
  sales('Sales', {'SO', 'POS', 'PS', 'SR', 'CN', 'CO'}),
  receipt('Receipt', {'PO', 'PM', 'RR', 'PR', 'RM'}),
  transfers('Transfers', {'ST'}),
  adjusted('Adjusted', {'SC', 'CNT', 'SA', 'ISA', 'ADJ', 'SAD', 'MSP'});

  const StockEntryGroup(this.label, this.types);
  final String label;

  /// Older records use other codes for the same kind of document.
  final Set<String> types;
}

/// One line of the stock ledger as the server keeps it.
typedef StockLedgerLine = ({
  String type,

  /// The document's date, without a time.
  DateTime? date,
  DateTime? enteredAt,
  String documentNo,
  String transId,
  int lineNo,
  String warehouse,

  /// Negative when stock went out.
  int change,
  String reference,
  String enteredBy,
});

/// A ledger line with the warehouse's balance around it.
class StockEntry {
  const StockEntry({required this.line, required this.before, this.from, this.to});

  final StockLedgerLine line;

  /// What [StockLedgerLine.warehouse] held before this line.
  final int before;

  /// Both ends of a transfer, when both are on record.
  final String? from;
  final String? to;

  int get change => line.change;
  int get after => before + change;
  bool get isOut => change < 0;

  /// When it was entered, unless that was on another day than the document's.
  DateTime? get time {
    final (at, day) = (line.enteredAt, line.date);
    if (at == null || day == null) return null;
    return at.year == day.year && at.month == day.month && at.day == day.day ? at : null;
  }

  String get typeLabel => switch (line.type) {
    'PO' => 'Purchase Receipt',
    'PM' => 'Purchase',
    'RR' => 'Goods Receiving',
    'PR' || 'RM' => 'Purchase Return',
    'SO' => 'Sales Invoice',
    'POS' || 'PS' => 'POS Sale',
    'SR' || 'CN' => 'Sales Return',
    'CO' => 'Consignment',
    'SC' || 'CNT' => 'Stock Count',
    'SA' || 'ISA' || 'ADJ' => 'Adjustment',
    'ST' => 'Transfer',
    'MSP' => 'Magazine Process',
    'SAD' => 'Subscription Adjustment',
    '' => 'Transaction',
    final other => other,
  };
}

/// Puts [lines] newest first and works each warehouse's balance back from what
/// it holds today, so the newest balance always agrees with the stock on hand.
List<StockEntry> stockEntries(List<StockLedgerLine> lines, Map<String, int> onHand) {
  final oldest = DateTime(0);
  final sorted = [...lines]
    ..sort((a, b) {
      for (final order in [
        (b.date ?? oldest).compareTo(a.date ?? oldest),
        (b.enteredAt ?? oldest).compareTo(a.enteredAt ?? oldest),
        b.transId.compareTo(a.transId),
        b.lineNo.compareTo(a.lineNo),
      ]) {
        if (order != 0) return order;
      }
      return 0;
    });

  // The two halves of a transfer share its number.
  final transfers = <String, ({Set<String> from, Set<String> to})>{};
  for (final line in lines.where((l) => l.type == 'ST')) {
    final ends = transfers.putIfAbsent(line.transId, () => (from: {}, to: {}));
    (line.change < 0 ? ends.from : ends.to).add(line.warehouse);
  }

  final balance = {...onHand};
  return [
    for (final line in sorted)
      () {
        final before = (balance[line.warehouse] ?? 0) - line.change;
        balance[line.warehouse] = before;
        final ends = line.type == 'ST' ? transfers[line.transId] : null;
        final known = ends != null && ends.from.length == 1 && ends.to.length == 1;
        return StockEntry(
          line: line,
          before: before,
          from: known ? ends.from.single : null,
          to: known ? ends.to.single : null,
        );
      }(),
  ];
}

enum StockPeriod {
  twoWeeks('2 weeks', 'Tap a day'),
  month('1 month', 'Tap a day'),
  threeMonths('3 months', 'Tap a week'),
  allTime('All time', 'Tap a bar');

  const StockPeriod(this.label, this.hint);
  final String label;
  final String hint;
}

/// A day, week, month, quarter or year of the timeline.
class StockSlot {
  const StockSlot({
    required this.start,
    required this.label,
    required this.tick,
    required this.open,
    required this.stockIn,
    required this.stockOut,
  });

  final DateTime start;
  final String label;

  /// Short label for the axis.
  final String tick;
  final int open;
  final int stockIn;
  final int stockOut;

  int get balance => open + stockIn - stockOut;
}

class StockTimeline {
  const StockTimeline._(this.label, this.slots);

  /// The balance of a warehouse, or of all, over [period] up to [today].
  /// [onHand] is what it holds now; earlier balances are worked back from it.
  factory StockTimeline({
    required List<StockEntry> entries,
    required int onHand,
    required StockPeriod period,
    required DateTime today,
  }) {
    final end = DateTime(today.year, today.month, today.day);
    // A document dated ahead has already moved the stock on hand.
    DateTime day(DateTime date) => date.isAfter(end) ? end : DateTime(date.year, date.month, date.day);
    final dated = [
      for (final entry in entries)
        if (entry.line.date case final date?) (day: day(date), change: entry.change),
    ];

    final starts = <DateTime>[];
    var monthsEach = 0;
    if (period == StockPeriod.allTime) {
      final first = dated.fold(end, (min, e) => e.day.isBefore(min) ? e.day : min);
      final months = (end.year - first.year) * 12 + end.month - first.month + 1;
      monthsEach = months <= 24 ? 1 : (months <= 72 ? 3 : 12);
      var start = DateTime(first.year, (first.month - 1) ~/ monthsEach * monthsEach + 1);
      while (!start.isAfter(end)) {
        starts.add(start);
        start = DateTime(start.year, start.month + monthsEach);
      }
    } else {
      final (count, days) = switch (period) {
        StockPeriod.twoWeeks => (14, 1),
        StockPeriod.month => (30, 1),
        _ => (13, 7),
      };
      for (var i = count; i > 0; i--) {
        starts.add(DateTime(end.year, end.month, end.day + 1 - i * days));
      }
    }

    final ins = List.filled(starts.length, 0);
    final outs = List.filled(starts.length, 0);
    for (final entry in dated) {
      final at = starts.lastIndexWhere((start) => !start.isAfter(entry.day));
      if (at < 0) continue;
      entry.change < 0 ? outs[at] -= entry.change : ins[at] += entry.change;
    }

    var open = onHand;
    for (var i = 0; i < starts.length; i++) {
      open += outs[i] - ins[i];
    }
    final slots = <StockSlot>[];
    for (final (i, start) in starts.indexed) {
      final last = i + 1 < starts.length
          ? DateTime(starts[i + 1].year, starts[i + 1].month, starts[i + 1].day - 1)
          : end;
      slots.add(
        StockSlot(
          start: start,
          label: switch (monthsEach) {
            0 => _range(start, last),
            1 => '${_months[start.month - 1]} ${start.year}',
            3 => 'Q${(start.month + 2) ~/ 3} ${start.year}',
            _ => '${start.year}',
          },
          tick: switch (monthsEach) {
            0 => '${start.day} ${_months[start.month - 1]}',
            1 => _months[start.month - 1],
            3 => "Q${(start.month + 2) ~/ 3} '${'${start.year}'.substring(2)}",
            _ => '${start.year}',
          },
          open: open,
          stockIn: ins[i],
          stockOut: outs[i],
        ),
      );
      open = slots.last.balance;
    }
    return StockTimeline._(monthsEach > 0 ? 'All time' : _range(starts.first, end), slots);
  }

  final String label;

  /// Oldest first. Never empty.
  final List<StockSlot> slots;

  /// The whole period as one slot.
  StockSlot get total => StockSlot(
    start: slots.first.start,
    label: label,
    tick: '',
    open: slots.first.open,
    stockIn: slots.fold(0, (sum, s) => sum + s.stockIn),
    stockOut: slots.fold(0, (sum, s) => sum + s.stockOut),
  );

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  static String _range(DateTime first, DateTime last) {
    final end = '${last.day} ${_months[last.month - 1]}';
    if (first == last) return end;
    return first.month == last.month ? '${first.day}–$end' : '${first.day} ${_months[first.month - 1]} – $end';
  }
}
