const shiftOpened = 'POS_SHIFT_OPENED';
const shiftClosed = 'POS_SHIFT_CLOSED';

/// One row of the signed-in user's inbox.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.isRead,
    required this.createdAt,
    this.docKey,
    this.data = const {},
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
    id: (json['id'] as num).toInt(),
    type: json['type'] as String? ?? '',
    title: json['title'] as String? ?? '',
    message: json['message'] as String? ?? '',
    isRead: json['read'] as bool? ?? false,
    createdAt: _serverTime(json['createdAt'] as String?),
    docKey: json['docKey'] as String?,
    data: json['data'] is Map ? Map<String, dynamic>.from(json['data'] as Map) : const {},
  );

  final int id;
  final String type;
  final String title;
  final String message;
  final bool isRead;

  /// In the phone's time zone.
  final DateTime? createdAt;
  final String? docKey;

  /// The event's figures. Empty for notification types that carry none.
  final Map<String, dynamic> data;

  bool get isShift => type == shiftOpened || type == shiftClosed;

  /// When the shift opened or closed, or else when the row was stored. The
  /// event's own time has an offset, so it stays right if the server's clock
  /// is not on UTC.
  DateTime? get happenedAt {
    final event = switch (type) {
      shiftOpened => data['openedAt'],
      shiftClosed => data['closedAt'],
      _ => null,
    };
    return DateTime.tryParse('$event')?.toLocal() ?? createdAt;
  }

  double? get totalSales => _number(data['totalSales']);
  double? get openingAmount => _number(data['openingAmount']);

  /// Null when unknown. Zero when under half a cent, as the server counts it.
  double? get variance {
    final value = _number(data['variance']);
    return value != null && value.abs() < .005 ? 0 : value;
  }

  String text(String key) => '${data[key] ?? ''}'.trim();

  ShiftReference? get shift => isShift ? ShiftReference.fromEvent(data, docKey: docKey, fallbackTime: createdAt) : null;

  AppNotification withRead(bool isRead) => AppNotification(
    id: id,
    type: type,
    title: title,
    message: message,
    isRead: isRead,
    createdAt: createdAt,
    docKey: docKey,
    data: data,
  );

  /// The server's clock runs on UTC and sends no offset.
  static DateTime? _serverTime(String? value) {
    final parsed = DateTime.tryParse(value ?? '');
    if (parsed == null || parsed.isUtc) return parsed?.toLocal();
    return DateTime.parse('${value}Z').toLocal();
  }

  static double? _number(Object? value) => value is num ? value.toDouble() : double.tryParse('$value');
}

/// Names one shift, and the days to look for it in.
class ShiftReference {
  const ShiftReference({
    required this.companyId,
    required this.branchId,
    required this.terminalId,
    required this.shiftNo,
    required this.from,
    required this.to,
  });

  final String companyId;
  final String branchId;
  final String terminalId;
  final String shiftNo;
  final DateTime from;
  final DateTime to;

  /// Reads a push's data or an inbox row's figures. Null when the shift cannot
  /// be named.
  static ShiftReference? fromEvent(Map<String, dynamic> data, {String? docKey, DateTime? fallbackTime}) {
    final key = docKey?.split(':');
    String part(String name, int index) {
      final value = '${data[name] ?? ''}'.trim();
      return value.isEmpty && key?.length == 4 ? key![index].trim() : value;
    }

    final companyId = part('companyId', 0);
    final branchId = part('branchId', 1);
    final terminalId = part('terminalId', 2);
    final shiftNo = part('shiftNo', 3);
    if ([companyId, branchId, terminalId, shiftNo].any((value) => value.isEmpty)) return null;

    // Shifts are searched by the shop's calendar day, so the day is read as it
    // is written. A day either side allows for a till near midnight.
    final opened = _writtenDay(data['openedAt']);
    final known = opened ?? _writtenDay(data['closedAt']) ?? _writtenDay((fallbackTime ?? DateTime.now()).toString())!;
    return ShiftReference(
      companyId: companyId,
      branchId: branchId,
      terminalId: terminalId,
      shiftNo: shiftNo,
      // Without an opening time the shift may have opened days before.
      from: DateTime(known.year, known.month, known.day - (opened == null ? 7 : 1)),
      to: DateTime(known.year, known.month, known.day + 1),
    );
  }

  static ShiftReference? fromQuery(Map<String, String> query) {
    final from = DateTime.tryParse(query['from'] ?? '');
    final to = DateTime.tryParse(query['to'] ?? '');
    final names = [for (final key in const ['companyId', 'branchId', 'terminalId', 'shiftNo']) query[key] ?? ''];
    if (from == null || to == null || names.any((name) => name.isEmpty)) return null;
    return ShiftReference(
      companyId: names[0],
      branchId: names[1],
      terminalId: names[2],
      shiftNo: names[3],
      from: from,
      to: to,
    );
  }

  /// The page that finds and shows the shift.
  String get location => Uri(
    path: '/pos-shifts/find',
    queryParameters: {
      'companyId': companyId,
      'branchId': branchId,
      'terminalId': terminalId,
      'shiftNo': shiftNo,
      'from': from.toIso8601String(),
      'to': to.toIso8601String(),
    },
  ).toString();

  static DateTime? _writtenDay(Object? value) {
    final text = '${value ?? ''}';
    return text.length < 10 ? null : DateTime.tryParse(text.substring(0, 10));
  }

  @override
  bool operator ==(Object other) => other is ShiftReference && other.location == location;

  @override
  int get hashCode => location.hashCode;
}
