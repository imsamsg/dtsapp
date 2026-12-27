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

/// "9h 46m", or "2d 3h" once a shift runs past a day.
String formatDuration(Duration value) {
  if (value.isNegative) return '–';
  if (value.inDays > 0) return '${value.inDays}d ${value.inHours % 24}h';
  if (value.inHours > 0) return '${value.inHours}h ${value.inMinutes % 60}m';
  return '${value.inMinutes}m';
}
