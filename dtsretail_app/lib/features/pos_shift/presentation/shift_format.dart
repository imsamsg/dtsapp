import 'package:intl/intl.dart';

final _money = NumberFormat.currency(symbol: r'$', decimalDigits: 2);
final _amount = NumberFormat('#,##0.00');
final _quantity = NumberFormat('#,##0.##');

String formatMoney(double value) => _money.format(value);

/// Money without a symbol, for amounts in another currency.
String formatAmount(double value) => _amount.format(value);

String formatQuantity(num value) => _quantity.format(value);

String formatClock(DateTime value) => DateFormat('h:mm a').format(value);

String formatDay(DateTime value) => DateFormat('EEE, d MMM yyyy').format(value);

/// "28 Dec 2026", "22–28 Dec 2026" or "28 Nov – 27 Dec 2026".
String formatDateRange(DateTime from, DateTime to) {
  final end = DateFormat('d MMM yyyy').format(to);
  if (from.year == to.year && from.month == to.month) return from.day == to.day ? end : '${from.day}–$end';
  return '${DateFormat(from.year == to.year ? 'd MMM' : 'd MMM yyyy').format(from)} – $end';
}

/// "Today", "Yesterday", or the date.
String formatDayHeading(DateTime day, {DateTime? now}) {
  final today = now ?? DateTime.now();
  bool isDay(DateTime other) => day.year == other.year && day.month == other.month && day.day == other.day;
  if (isDay(today)) return 'Today';
  if (isDay(DateTime(today.year, today.month, today.day - 1))) return 'Yesterday';
  return formatDay(day);
}

/// A server time as "28 Dec 2026, 4:20 PM", or only the day when it has none.
/// Text that is not a date is returned as it is.
String formatStamp(String value) {
  final time = DateTime.tryParse(value);
  if (time == null) return value;
  final hasTime = value.contains(':') && (time.hour != 0 || time.minute != 0);
  return DateFormat(hasTime ? 'd MMM yyyy, h:mm a' : 'd MMM yyyy').format(time);
}

/// "9h 46m", or "2d 3h" once a shift runs past a day.
String formatDuration(Duration value) {
  if (value.isNegative) return '–';
  if (value.inDays > 0) return '${value.inDays}d ${value.inHours % 24}h';
  if (value.inHours > 0) return '${value.inHours}h ${value.inMinutes % 60}m';
  return '${value.inMinutes}m';
}
