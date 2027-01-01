/// The private, typed command vocabulary. Unrecognized or incomplete speech
/// never becomes a mutation. A transcript is not executable code or a route.
enum VoiceIntent {
  navigate, create, back, search, find, stock, price, add, setQty, increaseQty,
  decreaseQty, remove, setPrice, setDiscount, clearDiscount, save, approve,
  complete, deleteDocument, updateStock, undo, cancel, help, unclear
}

class VoiceCommand {
  const VoiceCommand(this.intent, {this.target = '', this.value, this.percent = false, this.query = ''});
  final VoiceIntent intent;
  final String target;
  final double? value;
  final bool percent;

  /// What to look for on the page in [target], for [VoiceIntent.find].
  final String query;
}

/// Pages that "open <page> <what to find>" can search. Each server search
/// matches the text anywhere in the value, so the start, middle or end of a
/// title, code or document number all find it.
const voiceFindRoutes = <String, String>{
  'product': '/products', 'products': '/products',
  'stock pick': '/stock-picks', 'stock picks': '/stock-picks',
  'stock count': '/stock-counts', 'stock counts': '/stock-counts',
};

const voiceRoutes = <String, String>{
  'bnext': '/dashboard', 'home': '/dashboard', 'dashboard': '/dashboard', 'overview': '/dashboard',
  'products': '/products', 'product search': '/products', 'product': '/products',
  'stock balance': '/stock-balance', 'stock balances': '/stock-balance',
  'stock pick': '/stock-picks', 'stock picks': '/stock-picks',
  'stock count': '/stock-counts', 'stock counts': '/stock-counts',
  'purchase receiving': '/receive', 'purchase receive': '/receive',
  'receive': '/receive', 'pos shift': '/pos-shifts', 'pos shifts': '/pos-shifts',
  'notifications': '/notifications', 'settings': '/settings', 'profile': '/settings',
};

/// Screen-specific vocabulary biases supported native recognition engines.
/// It predicts words, never permissions or an item identity.
List<String> voicePredictionPhrases(String path) {
  final phrases = <String>{
    'BNext', 'open product', 'open stock pick', 'open stock picks', 'open stock count', 'open stock counts', 'create new stock pick',
    'create new stock count', 'product search', 'stock balance', 'check stock',
    'check price', 'search for', 'purchase receiving', 'POS shift', 'go back',
  };
  if (path.startsWith('/stock-picks/') || path.startsWith('/stock-counts/') ||
      path.startsWith('/receive')) {
    phrases.addAll(const [
      'add quantity', 'change quantity to', 'increase quantity by', 'reduce quantity by',
      'remove item', 'delete item', 'save document', 'approve document', 'undo last change',
    ]);
  }
  if (path.startsWith('/products')) {
    phrases.addAll(const ['unit price', 'change price to', 'apply discount', 'update stock']);
  }
  return phrases.toList(growable: false);
}

/// Whether the command only opens or searches a page, so it can run without
/// the review step.
bool voiceReadOnly(VoiceCommand command, String spoken) =>
    command.intent == VoiceIntent.search || command.intent == VoiceIntent.find ||
    (command.intent == VoiceIntent.navigate && directVoiceRoute(spoken) == command.target);

/// Human-readable prediction for the review screen. Displayed before the
/// command reaches any contextual handler or confirmation.
String voiceCommandPreview(VoiceCommand command) {
  final action = switch (command.intent) {
    VoiceIntent.navigate => 'Open',
    VoiceIntent.create => 'Create new',
    VoiceIntent.back => 'Go back',
    VoiceIntent.search => 'Search',
    VoiceIntent.find => switch (command.target) {
      '/stock-picks' => 'Find stock pick',
      '/stock-counts' => 'Find stock count',
      _ => 'Find product',
    },
    VoiceIntent.stock => 'Check stock',
    VoiceIntent.price => 'Check price',
    VoiceIntent.add => 'Add item',
    VoiceIntent.setQty => 'Set quantity',
    VoiceIntent.increaseQty => 'Increase quantity',
    VoiceIntent.decreaseQty => 'Decrease quantity',
    VoiceIntent.remove => 'Remove item',
    VoiceIntent.setPrice => 'Set price',
    VoiceIntent.setDiscount => 'Set discount',
    VoiceIntent.clearDiscount => 'Clear discount',
    VoiceIntent.save => 'Save document',
    VoiceIntent.approve => 'Approve document',
    VoiceIntent.complete => 'Complete document',
    VoiceIntent.deleteDocument => 'Delete document',
    VoiceIntent.updateStock => 'Update stock',
    VoiceIntent.undo => 'Undo last change',
    VoiceIntent.cancel => 'Cancel',
    VoiceIntent.help => 'Show voice help',
    VoiceIntent.unclear => 'Not clear. Edit or recapture.',
  };
  final target = command.intent == VoiceIntent.find ? command.query
      : command.target.startsWith('/') &&
      (command.intent == VoiceIntent.navigate || command.intent == VoiceIntent.create)
      ? command.target.substring(1).replaceAll('-', ' ') : command.target;
  final value = command.value;
  return [action, if (target.isNotEmpty) target,
    if (value != null) '${value % 1 == 0 ? value.toStringAsFixed(0) : value}${command.percent ? '%' : ''}',
  ].join(' · ');
}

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
  // Speech engines sometimes return formatted numeric values rather than
  // words. Accept thousands separators only in standard three-digit groups.
  if (RegExp(r'^\d{1,3}(?:,\d{3})+(?:\.\d+)?$').hasMatch(s)) {
    s = s.replaceAll(',', '');
  }
  if (money && RegExp(r'^.+ cents?$').hasMatch(s) && !s.contains('dollar')) {
    final cents = parseVoiceNumber(s.replaceFirst(RegExp(r' cents?$'), ''));
    if (cents != null && cents < 100 && cents % 1 == 0) return cents / 100;
  }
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
  final joined = _joinedDigits(words, money: money);
  if (joined != null) return joined;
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
    } else if (_small.containsKey(word) || RegExp(r'^\d{1,2}$').hasMatch(word)) {
      // A pause can split "twenty five" into "20" and "5".
      final n = _small[word] ?? int.parse(word);
      if (previous >= 0 && previous != 100 && !(previous >= 20 && n > 0 && n < 10)) return null;
      chunk += n;
      previous = n;
    } else {
      return null;
    }
  }
  return (total + chunk).toDouble();
}

/// Digits said one at a time, often with a short pause between them, such as
/// "one two three" or "1 2 3" for 123. The phone may also write each part it
/// heard as a number, such as "12 3". Tens then a unit ("20 5") is left to the
/// word rules, where it means 25. Not used for money, where "12 50" is a price.
double? _joinedDigits(List<String> words, {required bool money}) {
  if (money || words.length < 2) return null;
  final parts = <String>[];
  for (final word in words) {
    if (RegExp(r'^\d+$').hasMatch(word)) {
      parts.add(word);
    } else if (word == 'oh' && parts.isNotEmpty) {
      parts.add('0');
    } else if ((_small[word] ?? 10) < 10) {
      parts.add('${_small[word]}');
    } else {
      return null;
    }
  }
  final tens = int.tryParse(parts.first);
  if (parts.length == 2 && tens != null && tens >= 20 && tens % 10 == 0 && tens < 100 &&
      parts.last.length == 1 && parts.last != '0') {
    return null;
  }
  if (parts.join().length > 10) return null;
  return double.parse(parts.join());
}

/// Phones often hear "stock pic" for "stock pick", more so with an accent. Only
/// a whole document name after a command word is corrected, never an item name.
final _documentHeard = RegExp(
    r'^((?:open|go to|show|create|new|start|save|approve|delete)(?: (?:a|the|this|new))* )?'
    r'(?:stock|stocks|stop|stuck|stalk|stork|star|start|stark|talk|dock) ?'
    r'(?:(pick|picks|pic|pics|picking|pig|pigs|peak|peek|pit|big|bic|pink|pique|pictures?|tick)|'
    r'(count|counts|counting|counter|account|accounts|cound|cont|cow|town|mount))$');

String _correctDocument(String s) => s
    .replaceFirstMapped(_documentHeard, (m) => '${m[1] ?? ''}stock ${m[2] != null ? 'pick' : 'count'}')
    .replaceFirstMapped(_documentHeardBefore, (m) => '${m[1]}stock ${m[2] != null ? 'pick' : 'count'} ');

/// The same, followed by what to find: "open stock pic 12". Only after a
/// command word, so an item name that starts with "stock" is left alone.
final _documentHeardBefore = RegExp(
    r'^((?:open|go to|show|find|search(?: for)?|look up)(?: (?:a|the))? )'
    r'(?:stock|stocks|stop|stuck|stalk|stork|stark|dock) ?'
    r'(?:(pick|picks|pic|pics|picking|pig|pigs|peak|peek|pink|pique|tick)|'
    r'(count|counts|counting|counter|account|accounts|cound|cont)) ');

const _heardNumbers = {
  'to': 'two', 'too': 'two', 'for': 'four', 'fore': 'four', 'tree': 'three',
  'won': 'one', 'ate': 'eight', 'sick': 'six', 'sicks': 'six', 'fife': 'five', 'nein': 'nine',
};

/// Also the start of item names ("add free gift"), so only corrected at the end.
const _heardLastNumbers = {..._heardNumbers, 'free': 'three', 'tan': 'ten'};

/// Second reading of a sentence that made no sense as heard. Numbers are only
/// corrected where the command needs one.
String _correctCommand(String s) {
  return s
      .replaceFirst(RegExp(r'^(?:and do|on do|undue|undo it)$'), 'undo')
      .replaceFirst(RegExp(r'^(?:oppen|opening|hoping|open up) '), 'open ')
      .replaceFirst(RegExp(r'^safe(?= |$)'), 'save')
      .replaceFirst(RegExp(r'^(?:at|had|ad|ed|app|and|adding|added) '), 'add ')
      .replaceAll(RegExp(r'\b(?:quality|quantities|quantify|quan)\b'), 'quantity')
      .replaceFirstMapped(RegExp(r'^add (\w+)(?= .)'), (m) => 'add ${_heardNumbers[m[1]] ?? m[1]}')
      .replaceFirstMapped(RegExp(r'\b((?:quantity|qty)(?: to)?|by|to) (\w+)$'), (m) => '${m[1]} ${_heardLastNumbers[m[2]] ?? m[2]}');
}

// Match only complete page names. A detached plural suffix belongs to the
// document name, never to an arbitrary SKU or product title.
String? directVoiceRoute(String spoken) {
  final name = normalizeVoice(spoken)
      .replaceFirst(RegExp(r'^(?:hey bnext[, ]+|please )'), '')
      .replaceFirst(RegExp(r'^(?:open|go to|show) (?:the )?'), '')
      .replaceFirst(RegExp(r' (?:page|screen|please)$'), '')
      .replaceFirstMapped(RegExp(r'^stock[ -]?(pick|count)(?:[ ’\x27]?s)?$'),
          (m) => 'stock ' + m[1]!);
  return voiceRoutes[name];
}

String _productText(String input) {
  // Preserve leading zeroes even for long barcodes or grouped dictation.
  final parts = input.split(RegExp(r'[\s,\-]+'));
  final digits = StringBuffer();
  for (final part in parts) {
    if (RegExp(r'^\d+$').hasMatch(part)) {
      digits.write(part);
    } else if (part == 'oh') {
      digits.write('0');
    } else if (_small.containsKey(part) && _small[part]! < 10) {
      digits.write(_small[part]);
    } else {
      return input;
    }
  }
  return digits.toString();
}

/// A document number or code said in parts: "s p one two three" is SP123 and
/// "twenty five" is 25. Anything else stays as heard.
String _codeText(String input) {
  final parts = input.split(RegExp(r'[\s,\-]+'));
  final out = StringBuffer();
  var numberWords = <String>[];
  bool flush() {
    if (numberWords.isEmpty) return true;
    final n = parseVoiceNumber(numberWords.join(' '));
    numberWords = [];
    if (n == null || n % 1 != 0) return false;
    out.write(n.toInt());
    return true;
  }
  for (final part in parts) {
    if (part.isEmpty) continue;
    if (RegExp(r'^\d+$').hasMatch(part) || part == 'oh' && out.isNotEmpty) {
      if (!flush()) return input;
      out.write(part == 'oh' ? '0' : part);
    } else if (_small.containsKey(part) && _small[part]! < 10 && numberWords.isEmpty) {
      out.write(_small[part]);
    } else if (_small.containsKey(part) || part == 'hundred' || part == 'thousand' || part == 'and' && numberWords.isNotEmpty) {
      numberWords.add(part);
    } else if (RegExp(r'^[a-z]$').hasMatch(part) || RegExp(r'^[a-z]+\d+[a-z\d]*$').hasMatch(part)) {
      if (!flush()) return input;
      out.write(part.toUpperCase());
    } else {
      return input;
    }
  }
  if (!flush()) return input;
  return out.isEmpty ? input : out.toString();
}

final _find = RegExp(
    r'^(?:open|go to|show|find|search(?: for)?|look up)(?: (?:the|a))? (products?|stock picks?|stock counts?)'
    r'(?:[’\x27]s)?'
    r'(?: (?:for|with|number|no|id|code|called|named|matching|like|starting with|starts with|containing|contains|ending with|ends with))* (.+)$');

/// A number alone, or after "open", could be a product code or barcode, or
/// a stock pick or stock count number, so each is offered to choose from.
/// Empty when the words are anything else.
List<String> voiceNumberChoices(String spoken) {
  final s = normalizeVoice(spoken).replaceFirst(RegExp(r'^(?:hey bnext[, ]+|please )'), '');
  final m = RegExp(r'^(?:(?:open|show|find|search(?: for)?)(?: (?:the|a))? )?(?:number |no )?(.+)$').firstMatch(s);
  if (m == null) return const [];
  final digits = _codeText(m[1]!);
  if (!RegExp(r'^\d+$').hasMatch(digits)) return const [];
  return ['open product $digits', 'open stock pick $digits', 'open stock count $digits'];
}

final _reserved = RegExp(
    r'^(?:open|go|show|create|new|start|save|approve|submit|complete|delete|update|change|set|apply|'
    r'add|remove|increase|decrease|reduce|undo|cancel|stop|check|search|find|quantity|qty|price|discount|'
    r'please|hey bnext|stock|stocks|back|help)\b');

VoiceCommand parseVoiceCommand(String spoken) {
  final route = directVoiceRoute(spoken);
  if (route != null) return VoiceCommand(VoiceIntent.navigate, target: route);
  final s = _correctDocument(normalizeVoice(spoken).replaceFirst(RegExp(r'^(?:hey bnext[, ]+|please )'), ''));
  final command = _parse(s);
  if (command.intent != VoiceIntent.unclear) return command;
  final corrected = _parse(_correctDocument(_correctCommand(s)));
  if (corrected.intent != VoiceIntent.unclear) return corrected;
  if (_reserved.hasMatch(s) || s == 's' || s.startsWith('/') ||
      !RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(s)) return command;
  return VoiceCommand(VoiceIntent.search, target: _productText(s));
}

VoiceCommand _parse(String s) {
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
  // The first word is often lost, so a page's name alone opens it.
  if (voiceRoutes.containsKey(s)) return VoiceCommand(VoiceIntent.navigate, target: voiceRoutes[s]!);
  final create = RegExp(r'^(?:create|new|start)(?: a)?(?: new)? (stock pick|stock count)$').firstMatch(s);
  if (create != null) return VoiceCommand(VoiceIntent.create, target: voiceRoutes[create[1]]!);
  if (s == 'create new' || s == 'create' || s == 'new') return const VoiceCommand(VoiceIntent.create);
  final stock = RegExp(r'^(?:check stock(?: for| of)?|show stock for|stock for) (.+)$').firstMatch(s);
  if (stock != null) return VoiceCommand(VoiceIntent.stock, target: stock[1]!);
  final price = RegExp(r'^(?:check price(?: for| of)?|what is the price of) (.+)$').firstMatch(s);
  if (price != null) return VoiceCommand(VoiceIntent.price, target: price[1]!);
  final find = _find.firstMatch(s);
  if (find != null) {
    final route = voiceFindRoutes[find[1]]!;
    final raw = find[2]!.trim();
    final query = route == '/products' ? _productText(raw) : _codeText(raw);
    if (query.isNotEmpty && !const {'page', 'screen', 'please', 'list'}.contains(query)) {
      return VoiceCommand(VoiceIntent.find, target: route, query: query);
    }
  }
  // "Open" with any other words looks for a product with those words.
  final open = RegExp(r'^(?:open|show)(?: (?:the|a))? ([\p{L}\p{N}].*)$', unicode: true).firstMatch(s);
  if (open != null && !RegExp(r'^(?:stock|stocks|new|page|screen|document)\b').hasMatch(open[1]!)) {
    final query = _productText(open[1]!.trim());
    return VoiceCommand(VoiceIntent.find, target: '/products', query: query);
  }
  final search = RegExp(r'^(?:search(?: for)?|find) (.+)$').firstMatch(s);
  if (s == 'search for') return unclear;
  if (search != null) return VoiceCommand(VoiceIntent.search, target: _productText(search[1]!));
  final clear = RegExp(r'^remove discount (?:for|from) (.+)$').firstMatch(s);
  if (clear != null) return VoiceCommand(VoiceIntent.clearDiscount, target: clear[1]!);
  final remove = RegExp(r'^(?:remove|delete)(?: item)? (.+)$').firstMatch(s);
  if (remove != null && !RegExp(r'\b(?:all|everything|and)\b').hasMatch(remove[1]!)) {
    return VoiceCommand(VoiceIntent.remove, target: remove[1]!);
  }
  // Field-first, item-first, and quantity-first forms; no greedy guess on
  // compound instructions or unlabeled numbers embedded in an item name.
  final patterns = <(VoiceIntent, RegExp, int, int)>[
    (VoiceIntent.setQty, RegExp(r'^(?:change|set) (.+?) (?:with )?(?:quantity|qty) (?:to )?(.+)$'), 1, 2),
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
    final words = s.substring(4).replaceFirst(RegExp(r'^(?:quantity|qty) '), '').split(' ');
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
