/// Rank only the candidates actually supplied by the existing search API or
/// the active document. No fuzzy score is used as authorization to mutate.
String _key(String value) => value.toLowerCase()
    .replaceAllMapped(RegExp(r'(\d)(kg|g|ml|l|pcs?)\b'), (m) => '${m[1]} ${m[2]}')
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

String _literal(String value) => value.toLowerCase().trim();
String _compact(String value) => _key(value).replaceAll(' ', '');

/// How many letters differ between two texts.
int voiceDistance(String a, String b) {
  var row = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 0; i < a.length; i++) {
    final next = <int>[i + 1];
    for (var j = 0; j < b.length; j++) {
      final substitution = row[j] + (a[i] == b[j] ? 0 : 1);
      final deletion = row[j + 1] + 1;
      final insertion = next[j] + 1;
      next.add([substitution, deletion, insertion].reduce((x, y) => x < y ? x : y));
    }
    row = next;
  }
  return row.last;
}

int voiceMatchScore(String query, String title, String code, String barcode) {
  final q = _key(query), t = _key(title);
  if (q.isEmpty) return 0;
  if (_literal(query) == _literal(code) || _literal(query) == _literal(barcode)) return 1000;
  if (q == t) return 900;
  // Spaced-out SKU/barcode dictation is useful, but requires the chooser.
  final compact = _compact(query);
  if (compact.length >= 4 && RegExp(r'\d').hasMatch(compact) &&
      (compact == _compact(code) || compact == _compact(barcode))) return 850;
  final words = q.split(' ');
  final titleWords = t.split(' ');
  // Do not confuse pack sizes or numbered variants (5 kg vs 10 kg).
  if (words.any((word) => RegExp(r'^[0-9]+$').hasMatch(word) && !titleWords.contains(word))) return 0;
  if (t.startsWith('$q ')) return 800;
  if (t.contains(q)) return 750;
  if (words.every(titleWords.contains)) return 700;
  final matched = words.where(titleWords.contains).length;
  // A short, bounded token edit helps when a recognizer misspells a brand
  // in a longer product name. These matches always require a chooser.
  final fuzzy = words.where((word) => !titleWords.contains(word) && word.length >= 4 &&
      titleWords.any((candidate) => candidate.length >= 4 && candidate.length <= 40 &&
          word.length <= 40 && voiceDistance(word, candidate) <= (word.length >= 7 ? 2 : 1))).length;
  if (matched + fuzzy == words.length && fuzzy > 0) return 650 - 20 * fuzzy;
  if (matched > 0) return 400 + (200 * matched ~/ words.length);
  if (q.length >= 4 && q.length <= 64 && t.length <= 120) {
    final distance = voiceDistance(q, t);
    if (distance <= 2) return 200 - distance * 20;
  }
  return 0;
}

List<T> rankVoiceMatches<T>(Iterable<T> candidates, String query,
    {required String Function(T) title, required String Function(T) code, required String Function(T) barcode}) {
  final ranked = [
    for (final item in candidates)
      (item: item, score: voiceMatchScore(query, title(item), code(item), barcode(item)))
  ]..removeWhere((entry) => entry.score == 0);
  ranked.sort((a, b) {
    final score = b.score.compareTo(a.score);
    return score != 0 ? score : title(a.item).compareTo(title(b.item));
  });
  return [for (final entry in ranked) entry.item];
}
