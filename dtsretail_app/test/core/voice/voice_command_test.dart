import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/core/voice/voice_command.dart';
import 'package:dtsretail_app/core/voice/voice_match.dart';

void main() {
  test('stock list commands and split plurals resolve to distinct routes', () {
    for (final phrase in ['Open Stock Picks', 'Open stock pick s', 'stock-picks', 'stockpick']) {
      expect(parseVoiceCommand(phrase).target, '/stock-picks', reason: phrase);
    }
    for (final phrase in ['Open Stock Count', 'Open stock counts', 'stock count s', 'stockcount']) {
      expect(parseVoiceCommand(phrase).target, '/stock-counts', reason: phrase);
    }
  });

  test('bare titles and codes default to product search, not incomplete actions', () {
    for (final (spoken, expected) in [
      ('00 123 456', '00123456'), ('zero zero one two three', '00123'),
      ('Garden & Home', 'garden & home'), ('BK-042', 'bk-042'), ('7', '7'),
      ('search for stock count', 'stock count'),
    ]) {
      final result = parseVoiceCommand(spoken);
      expect(result.intent, VoiceIntent.search);
      expect(result.target, expected);
    }
    for (final phrase in ['', 's', 'open stock', 'search for', 'add five', 'approve random item']) {
      expect(parseVoiceCommand(phrase).intent, VoiceIntent.unclear);
    }
  });

  test('navigates only registered screens', () {
    expect(parseVoiceCommand('Open stock pick').target, '/stock-picks');
    expect(parseVoiceCommand('Create new stock count').intent, VoiceIntent.create);
    expect(parseVoiceCommand('Open /admin').intent, VoiceIntent.unclear);
  });
  test('parses item names and labeled quantity without confusing package size', () {
    final cmd = parseVoiceCommand('Add basmati rice 5kg quantity ten');
    expect(cmd.intent, VoiceIntent.add);
    expect(cmd.target, 'basmati rice 5kg');
    expect(cmd.value, 10);
    final other = parseVoiceCommand('Add qty 5 for basmati rice');
    expect(other.intent, VoiceIntent.add);
    expect(other.value, 5);
    expect(other.target, 'basmati rice');
    expect(parseVoiceCommand('Add twenty five jasmine rice').value, 25);
    expect(parseVoiceCommand('Change basmati rice quantity to ten').intent, VoiceIntent.setQty);
    expect(parseVoiceCommand('Reduce basmati rice by two').intent, VoiceIntent.decreaseQty);
    expect(parseVoiceCommand('Add five more basmati rice').intent, VoiceIntent.increaseQty);
  });
  test('prices and numbers', () {
    expect(parseVoiceNumber('two point five'), 2.5);
    expect(parseVoiceNumber('twelve dollars fifty', money: true), 12.5);
    expect(parseVoiceNumber('twelve fifty', money: true), 12.5);
    expect(parseVoiceNumber('twelve fifty'), isNull);
    expect(parseVoiceNumber('-1'), isNull);
    expect(parseVoiceCommand('Change rice price to twelve dollars fifty').value, 12.5);
    expect(parseVoiceCommand('Set rice discount to ten percent').percent, true);
  });
  test('predicts screen vocabulary and formatted quantities', () {
    expect(voicePredictionPhrases('/stock-picks/new'), contains('change quantity to'));
    expect(voicePredictionPhrases('/dashboard'), isNot(contains('change quantity to')));
    expect(parseVoiceCommand('add qty 5 rice').value, 5);
    expect(parseVoiceCommand('change rice with quantity 10').target, 'rice');
    expect(parseVoiceNumber('1,250'), 1250);
    expect(parseVoiceNumber('fifty cents', money: true), .5);
    expect(parseVoiceNumber('12,50'), isNull);
    expect(voiceCommandPreview(parseVoiceCommand('add qty 5 rice')), 'Add item · rice · 5');
  });

  test('product prediction handles pack sizes and minor brand spelling errors', () {
    expect(voiceMatchScore('basmati rice 5kg', 'Basmati Rice 5 kg', 'B', '456'), 900);
    expect(voiceMatchScore('basmati rice 5kg', 'Basmati Rice 10 kg', 'B', '456'), 0);
    final score = voiceMatchScore('basmaty rice', 'Premium Basmati Rice 5kg', 'B', '456');
    expect(score, greaterThan(600));
    expect(score, lessThan(900));
    expect(voiceMatchScore('123 456', 'Rice', 'B', '123456'), 850);
  });

  test('invalid and compound commands fail closed', () {
    for (final text in ['save and approve', 'remove all items', 'add five rice and ten oil',
      'add rice quantity negative two', 'add rice quantity', 'change qty to ten',
      'approve random item']) {
      expect(parseVoiceCommand(text).intent, VoiceIntent.unclear, reason: text);
    }
    expect(parseVoiceCommand('Save stock pick').intent, VoiceIntent.save);
    expect(parseVoiceCommand('Approve this stock count').intent, VoiceIntent.approve);
    expect(parseVoiceCommand('Delete this stock pick').intent, VoiceIntent.deleteDocument);
    expect(parseVoiceCommand('Remove basmati rice').intent, VoiceIntent.remove);
  });
  test('exact identifiers first, then exact title and keyword matches', () {
    final candidates = [
      (title: 'Organic Basmati Rice', code: 'C', barcode: '323'),
      (title: 'Basmati Rice', code: 'B', barcode: '456'),
      (title: 'Other Rice', code: 'basmati rice', barcode: '789'),
      (title: 'Cooking Oil', code: 'O', barcode: '012'),
    ];
    final result = rankVoiceMatches(candidates, 'basmati rice',
        title: (p) => p.title, code: (p) => p.code, barcode: (p) => p.barcode);
    expect(result.map((p) => p.code), ['basmati rice', 'B', 'C']);
    expect(voiceMatchScore('456', 'Basmati Rice', 'B', '456'), 1000);
  });

  test('joins numbers said in parts or with a short pause', () {
    expect(parseVoiceNumber('one two three'), 123);
    expect(parseVoiceNumber('1 2 3'), 123);
    expect(parseVoiceNumber('12 3'), 123);
    expect(parseVoiceNumber('oh five'), isNull); // "oh" only after a digit
    expect(parseVoiceNumber('one oh five'), 105);
    expect(parseVoiceNumber('20 5'), 25);
    expect(parseVoiceNumber('twenty 5'), 25);
    expect(parseVoiceNumber('2 0'), 20);
    // Prices keep their own rule: "12 50" is not 1250.
    expect(parseVoiceNumber('12 50', money: true), isNot(1250));
    final add = parseVoiceCommand('add 2 5 of harry potter');
    expect((add.intent, add.value, add.target), (VoiceIntent.add, 25, 'harry potter'));
    final qty = parseVoiceCommand('change quantity to one two for basmati');
    expect((qty.intent, qty.value, qty.target), (VoiceIntent.setQty, 12, 'basmati'));
    final prefix = parseVoiceCommand('add twenty 5 basmati rice');
    expect((prefix.intent, prefix.value, prefix.target), (VoiceIntent.add, 25, 'basmati rice'));
  });

  test('open a page and find what was said', () {
    for (final (spoken, route, query) in [
      ('Open product harry potter', '/products', 'harry potter'),
      ('open products 9 7 8 0 1', '/products', '97801'),
      ('find product starting with harry', '/products', 'harry'),
      ('open stock pick 123', '/stock-picks', '123'),
      ('Open stock pick one two three', '/stock-picks', '123'),
      ('open stock pick number twenty five', '/stock-picks', '25'),
      ('open stock pic 45', '/stock-picks', '45'),
      ('open stock picks ending with 0 7', '/stock-picks', '07'),
      ('open stock count s c 1 2', '/stock-counts', 'SC12'),
      ('search for stock count containing 88', '/stock-counts', '88'),
      ('show the stock counts sc2601', '/stock-counts', 'SC2601'),
    ]) {
      final c = parseVoiceCommand(spoken);
      expect((c.intent, c.target, c.query), (VoiceIntent.find, route, query), reason: spoken);
    }
    // A page name alone still opens the page.
    expect(parseVoiceCommand('open stock pick').intent, VoiceIntent.navigate);
    expect(parseVoiceCommand('open products page').intent, VoiceIntent.navigate);
    expect(voiceCommandPreview(parseVoiceCommand('open stock pick 12')), 'Find stock pick · 12');
  });

  test('"open" with other words finds a product; numbers offer every kind', () {
    final c = parseVoiceCommand('open harry potter');
    expect((c.intent, c.target, c.query), (VoiceIntent.find, '/products', 'harry potter'));
    expect(parseVoiceCommand('open settings').intent, VoiceIntent.navigate);
    expect(parseVoiceCommand('open unknown').query, 'unknown');
    expect(parseVoiceCommand('open stock').intent, VoiceIntent.unclear);
    expect(voiceNumberChoices('open 123'), ['open product 123', 'open stock pick 123', 'open stock count 123']);
    expect(voiceNumberChoices('one two three'), ['open product 123', 'open stock pick 123', 'open stock count 123']);
    expect(voiceNumberChoices('open number 45'), hasLength(3));
    expect(voiceNumberChoices('open harry potter'), isEmpty);
    expect(voiceNumberChoices('add 5 of rice'), isEmpty);
    expect(voiceNumberChoices('open stock pick 12'), isEmpty);
  });
}

