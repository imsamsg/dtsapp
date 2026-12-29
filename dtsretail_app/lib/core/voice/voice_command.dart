/// The private, typed command vocabulary. Unrecognized or incomplete speech
/// never becomes a mutation. A transcript is not executable code or a route.
enum VoiceIntent {
  navigate, create, back, search, stock, price, add, setQty, increaseQty,
  decreaseQty, remove, setPrice, setDiscount, clearDiscount, save, approve,
  complete, deleteDocument, updateStock, undo, cancel, help, unclear
}

class VoiceCommand {
  const VoiceCommand(this.intent, {this.target = '', this.value, this.percent = false});
  final VoiceIntent intent;
  final String target;
  final double? value;
  final bool percent;
}

const voiceRoutes = <String, String>{
  'bnext': '/dashboard', 'home': '/dashboard', 'dashboard': '/dashboard', 'overview': '/dashboard',
  'products': '/products', 'product search': '/products', 'product': '/products',
  'stock pick': '/stock-picks', 'stock picks': '/stock-picks',
  'stock count': '/stock-counts', 'stock counts': '/stock-counts',
  'purchase receiving': '/receive', 'purchase receive': '/receive',
  'receive': '/receive', 'pos shift': '/pos-shifts', 'pos shifts': '/pos-shifts',
  'notifications': '/notifications', 'settings': '/settings', 'profile': '/settings',
};

String normalizeVoice(String text) => text.toLowerCase().trim()
    .replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'[.!?]+$'), '');

const _small = {
  'zero': 0, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5,
  'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10,
  'eleven': 11, 'twelve': 12, 'thirteen': 13, 'fourteen': 14, 'fifteen': 15,
  'sixteen': 16, 'seventeen': 17, 'eighteen': 18, 'nineteen': 19,
  'twenty': 20, 'thirty': 30, 'forty': 40, 'fifty': 50, 'sixty': 60,
  'seventy': 70, 'eighty': 80, 'ninety': 90,
};

/// Strict English number parsing. Preserve item codes separately; don't
/// transliterate a product name or remove its digits. Reject malformed numbers.
double? parseVoiceNumber(String raw, {bool money = false}) {
  var s = normalizeVoice(raw).replaceAll(RegExp(r'^[\$]'), '');
  s = s.replaceAll(RegExp(r'\b(?:singapore dollars?|dollars?|sgd)\b'), ' dollars ')
      .replaceAll(RegExp(r'\s+'), ' ').trim();
  if (money && s.contains('dollars')) {
    final parts = s.split('dollars');
    if (parts.length != 2) return null;
    final dollars = parseVoiceNumber(parts[0]);
    final tail = parts[1].trim().replaceFirst(RegExp(r'^and '), '')
        .replaceFirst(RegExp(r'\s+cents?$'), '');
    final cents = tail.isEmpty ? 0.0 : parseVoiceNumber(tail);
    if (dollars == null || cents == null || cents >= 100 || cents % 1 != 0) return null;
    return dollars + cents / 100;
  }
  final numeric = double.tryParse(s);
  if (numeric != null) return numeric.isFinite && numeric >= 0 ? numeric : null;
  final decimal = s.split(' point ');
  if (decimal.length == 2) {
    final whole = parseVoiceNumber(decimal.first);
    final digits = decimal.last.split(' ').map((w) => _small[w] ?? int.tryParse(w)).toList();
    if (whole == null || whole % 1 != 0 || digits.any((d) => d == null || d < 0 || d > 9)) return null;
    return double.tryParse('${whole.toInt()}.${digits.join()}');
  }
  if (decimal.length != 1 || s.isEmpty) return null;
  final words = s.split(RegExp(r'[ -]+'));
  // "twelve fifty" is unambiguous in a price field, not a quantity.
  if (money && words.length == 2 && (_small[words.first] ?? 0) > 0 &&
      (_small[words.first] ?? 0) < 20 && (_small[words.last] ?? 0) >= 20) {
    return _small[words.first]! + _small[words.last]! / 100;
  }
  var total = 0;
  var chunk = 0;
  var previous = -1;
  for (final word in words) {
    if (word == 'and' && previous == 100) continue;
    if (word == 'hundred' && chunk >= 1 && chunk <= 9 && previous < 10) {
      chunk *= 100;
      previous = 100;
    } else if (word == 'thousand' && chunk > 0 && total == 0) {
      total = chunk * 1000;
      chunk = 0;
      previous = -1;
    } else if (_small.containsKey(word)) {
      final n = _small[word]!;
      if (previous >= 0 && previous != 100 && !(previous >= 20 && n > 0 && n < 10)) return null;
      chunk += n;
      previous = n;
    } else {
      return null;
    }
  }
  return (total + chunk).toDouble();
}

VoiceCommand parseVoiceCommand(String spoken) {
  final s = normalizeVoice(spoken).replaceFirst(RegExp(r'^(?:hey bnext[, ]+|please )'), '');
  const unclear = VoiceCommand(VoiceIntent.unclear);
  if (s.isEmpty) return unclear;
  if (const ['cancel', 'stop', 'never mind'].contains(s)) return const VoiceCommand(VoiceIntent.cancel);
  if (s == 'undo' || s == 'undo last change') return const VoiceCommand(VoiceIntent.undo);
  if (s == 'help' || s == 'what can i say') return const VoiceCommand(VoiceIntent.help);
  if (s == 'go back' || s == 'back') return const VoiceCommand(VoiceIntent.back);
  if (s == 'go home') return const VoiceCommand(VoiceIntent.navigate, target: '/dashboard');
  final action = <VoiceIntent, RegExp>{
    VoiceIntent.save: RegExp(r'^save(?: (?:this |the )?(?:document|stock pick|pick|stock count|count|draft|changes|product))?$'),
    VoiceIntent.approve: RegExp(r'^approve(?: (?:this |the )?(?:document|stock pick|pick|stock count|count|receipt))?$'),
    VoiceIntent.complete: RegExp(r'^(?:complete|submit)(?: (?:this |the )?(?:receipt|document|receiving))?$'),
    VoiceIntent.deleteDocument: RegExp(r'^delete (?:this |the )?(?:document|stock pick|pick|stock count|count)$'),
    VoiceIntent.updateStock: RegExp(r'^update stock$'),
  };
  for (final entry in action.entries) {
    if (entry.value.hasMatch(s)) return VoiceCommand(entry.key);
  }
  final nav = RegExp(r'^(?:open|go to|show) (?:the )?(.+)$').firstMatch(s);
  if (nav != null && voiceRoutes.containsKey(nav[1])) {
    return VoiceCommand(VoiceIntent.navigate, target: voiceRoutes[nav[1]]!);
  }
  final create = RegExp(r'^(?:create|new|start)(?: a)?(?: new)? (stock pick|stock count)$').firstMatch(s);
  if (create != null) return VoiceCommand(VoiceIntent.create, target: voiceRoutes[create[1]]!);
  if (s == 'create new' || s == 'create' || s == 'new') return const VoiceCommand(VoiceIntent.create);
  final stock = RegExp(r'^(?:check stock(?: for| of)?|show stock for|stock for) (.+)$').firstMatch(s);
  if (stock != null) return VoiceCommand(VoiceIntent.stock, target: stock[1]!);
  final price = RegExp(r'^(?:check price(?: for| of)?|what is the price of) (.+)$').firstMatch(s);
  if (price != null) return VoiceCommand(VoiceIntent.price, target: price[1]!);
  final search = RegExp(r'^(?:search(?: for)?|find) (.+)$').firstMatch(s);
  if (search != null) return VoiceCommand(VoiceIntent.search, target: search[1]!);
  final clear = RegExp(r'^remove discount (?:for|from) (.+)$').firstMatch(s);
  if (clear != null) return VoiceCommand(VoiceIntent.clearDiscount, target: clear[1]!);
  final remove = RegExp(r'^(?:remove|delete)(?: item)? (.+)$').firstMatch(s);
  if (remove != null && !RegExp(r'\b(?:all|everything|and)\b').hasMatch(remove[1]!)) {
    return VoiceCommand(VoiceIntent.remove, target: remove[1]!);
  }
  // Field-first, item-first, and quantity-first forms; no greedy guess on
  // compound instructions or unlabeled numbers embedded in an item name.
  final patterns = <(VoiceIntent, RegExp, int, int)>[
    (VoiceIntent.setQty, RegExp(r'^(?:change|set) (.+?) (?:quantity|qty) (?:to )?(.+)$'), 1, 2),
    (VoiceIntent.setQty, RegExp(r'^(?:change |set )?(?:quantity|qty) (?:to )?(.+?) (?:for|of) (.+)$'), 2, 1),
    (VoiceIntent.setPrice, RegExp(r'^(?:change|set) (.+?) (?:unit |selling )?price (?:to )?(.+)$'), 1, 2),
    (VoiceIntent.setPrice, RegExp(r'^(?:change |set )?(?:unit |selling )?price (?:to )?(.+?)(?: (?:for|of) (.+))?$'), 2, 1),
    (VoiceIntent.setDiscount, RegExp(r'^(?:set|apply|change) (.+?) discount (?:to )?(.+)$'), 1, 2),
    (VoiceIntent.increaseQty, RegExp(r'^(?:increase|add more to) (.+?) by (.+)$'), 1, 2),
    (VoiceIntent.decreaseQty, RegExp(r'^(?:decrease|reduce) (.+?) by (.+)$'), 1, 2),
    (VoiceIntent.increaseQty, RegExp(r'^add (.+?) more (?:of )?(.+)$'), 2, 1),
    (VoiceIntent.add, RegExp(r'^add (?:item )?(.+?)[, ]+(?:quantity|qty) (.+)$'), 1, 2),
    (VoiceIntent.add, RegExp(r'^add (?:quantity |qty )?(.+?) (?:for|of) (.+)$'), 2, 1),
  ];
  for (final (intent, pattern, targetGroup, valueGroup) in patterns) {
    final m = pattern.firstMatch(s);
    if (m == null) continue;
    final target = (m[targetGroup] ?? '').trim();
    var valueText = m[valueGroup]!.trim();
    final percent = valueText.endsWith('%') || valueText.endsWith(' percent');
    if (percent) valueText = valueText.replaceFirst(RegExp(r'(?:\s*%| percent)$'), '');
    if (RegExp(r'\b(?:and|then)\b.*\b(?:add|remove|delete|save|approve|price|qty|quantity|discount)\b').hasMatch(s)) {
      return unclear;
    }
    if (RegExp(r'\b(?:quantity|qty|price|discount|approve|save|remove|delete|then|and)\b').hasMatch(target)) continue;
    if (percent && intent != VoiceIntent.setDiscount) continue;
    final value = parseVoiceNumber(valueText, money: intent == VoiceIntent.setPrice || (intent == VoiceIntent.setDiscount && !percent));
    if (value != null && value.isFinite && value >= 0 && value <= 1000000000 &&
        (intent != VoiceIntent.add || value > 0) && (!percent || value <= 100)) {
      return VoiceCommand(intent, target: target, value: value, percent: percent);
    }
  }
  if (s.startsWith('add ') && !s.contains(' and ') && !s.contains(' then ')) {
    final words = s.substring(4).split(' ');
    // Prefer the longest valid numeric prefix; product identifiers remain text.
    for (var i = words.length - 1; i >= 1; i--) {
      final value = parseVoiceNumber(words.take(i).join(' '));
      final name = words.skip(i).join(' ');
      if (value != null && value > 0 && value <= 1000000000 &&
          !RegExp(r'\b(?:quantity|qty|price|discount|approve|save|remove|delete|for|of)\b').hasMatch(name)) {
        return VoiceCommand(VoiceIntent.add, target: name, value: value);
      }
    }
  }
  return unclear;
}
