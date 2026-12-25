import 'receive_models.dart';

/// One item line as read from a supplier document.
class ScannedLine {
  ScannedLine.fromJson(Map<String, dynamic> json)
    : description = (json['description'] as String?) ?? '',
      code = (json['code'] as String?) ?? '',
      quantity = ((json['quantity'] as num?) ?? 0).toDouble(),
      unitPrice = (json['unitPrice'] as num?)?.toDouble(),
      confidence = ((json['confidence'] as num?) ?? 0).toDouble();

  final String description;
  final String code;
  final double quantity;
  final double? unitPrice;
  final double confidence;
}

/// sure: same code, clearly read. check: needs the user's tick. none: not on an order.
enum MatchKind { sure, check, none }

typedef ScanMatch = ({ScannedLine scanned, PoLine? line, MatchKind kind});

const _minConfidence = 80;

ScanMatch matchScannedLine(ScannedLine scanned, List<PoLine> orderLines) {
  final open = orderLines.where((l) => l.lockedBy == null).toList();
  final byCode = scanned.code.isEmpty ? null : open.where((l) => l.matches(scanned.code)).firstOrNull;
  if (byCode != null) {
    final sure = scanned.confidence >= _minConfidence && scanned.quantity > 0;
    return (scanned: scanned, line: byCode, kind: sure ? MatchKind.sure : MatchKind.check);
  }
  PoLine? best;
  var bestScore = 0.5;
  for (final line in open) {
    final score = nameSimilarity(scanned.description, line.description);
    if (score >= bestScore) {
      best = line;
      bestScore = score;
    }
  }
  return (scanned: scanned, line: best, kind: best == null ? MatchKind.none : MatchKind.check);
}

/// Share of words in common (0 to 1), allowing the abbreviations suppliers use:
/// "STK" counts as "stick" and "21" as "21g".
double nameSimilarity(String a, String b) {
  List<String> words(String s) => s.toLowerCase().split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();
  bool abbreviates(String short, String long) {
    if (short == long) return true;
    if (short.length < 2 || long.isEmpty || short[0] != long[0]) return false;
    if (RegExp(r'^\d+$').hasMatch(short)) return RegExp('^$short[a-z]+\$').hasMatch(long);
    var i = 0;
    for (var j = 0; j < long.length && i < short.length; j++) {
      if (long[j] == short[i]) i++;
    }
    return short.length >= 3 && i == short.length;
  }

  final left = words(a);
  final right = words(b);
  if (left.isEmpty || right.isEmpty) return 0;
  var common = 0;
  for (final word in left) {
    final at = right.indexWhere((other) => abbreviates(word, other) || abbreviates(other, word));
    if (at != -1) {
      common++;
      right.removeAt(at);
    }
  }
  return 2 * common / (left.length + words(b).length);
}
