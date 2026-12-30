import 'package:mobile_scanner/mobile_scanner.dart';

const _retail = {
  BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA, BarcodeFormat.upcE,
};

/// Validate only fixed-length GTIN symbologies, not arbitrary company labels.
/// UPC-E has a compressed GTIN; leave its checksum to the native decoder.
bool isValidCameraBarcode(Barcode code) {
  final raw = code.rawValue;
  if (raw == null || raw.trim().isEmpty) return false;
  final length = switch (code.format) {
    BarcodeFormat.ean13 => 13,
    BarcodeFormat.ean8 => 8,
    BarcodeFormat.upcA => 12,
    BarcodeFormat.upcE => 8,
    _ => null,
  };
  if (length == null) return true;
  if (raw.length != length || !RegExp(r'^\d+$').hasMatch(raw)) return false;
  if (code.format == BarcodeFormat.upcE) return true;
  var sum = 0;
  for (var i = 0; i < raw.length; i++) {
    sum += (raw.codeUnitAt(raw.length - 1 - i) - 48) * (i.isEven ? 1 : 3);
  }
  return sum % 10 == 0;
}

/// Prefer retail product codes, then the largest candidate in the scan window.
String? bestBarcode(List<Barcode> barcodes) {
  Barcode? best;
  for (final code in barcodes) {
    if (!isValidCameraBarcode(code)) continue;
    if (best == null) {
      best = code;
      continue;
    }
    final product = _retail.contains(code.format);
    final bestProduct = _retail.contains(best.format);
    if (product == bestProduct
        ? code.size.width * code.size.height > best.size.width * best.size.height
        : product) {
      best = code;
    }
  }
  return best?.rawValue;
}

/// One stable read requires two separate, consecutive detection callbacks.
/// Track every visible accepted code (not just the winner) to avoid duplicate
/// counts when another label temporarily becomes larger. Native platforms can
/// omit empty frames, so elapsed time is a conservative disappearance heuristic.
class BarcodeRecognition {
  BarcodeRecognition({DateTime Function() now = DateTime.now}) : _now = now;

  final DateTime Function() _now;
  static const stabilityWindow = Duration(milliseconds: 900);
  static const rearmAfter = Duration(milliseconds: 2500);
  final _accepted = <String, DateTime>{};
  String? _pending;
  DateTime? _pendingAt;

  void resetPending() {
    _pending = null;
    _pendingAt = null;
  }

  String? observe(List<Barcode> barcodes) {
    final now = _now();
    _accepted.removeWhere((_, seen) => now.difference(seen) > rearmAfter);
    for (final barcode in barcodes.where(isValidCameraBarcode)) {
      final raw = barcode.rawValue!;
      if (_accepted.containsKey(raw)) _accepted[raw] = now;
    }
    final winner = bestBarcode(barcodes);
    if (winner == null || _accepted.containsKey(winner)) {
      resetPending();
      return null;
    }
    if (_pending == winner && now.difference(_pendingAt!) <= stabilityWindow) {
      _accepted[winner] = now;
      resetPending();
      return winner;
    }
    _pending = winner;
    _pendingAt = now;
    return null;
  }
}
