import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/core/voice/voice_command.dart';
import 'package:dtsretail_app/core/voice/voice_transcript.dart';

void main() {
  test('detached plural suffix preserves the stock list and cannot run alone', () {
    for (final phrase in ['Open Stock Pick', 'Open Stock Picks', 'Open Stock Count']) {
      final heard = VoiceTranscript()..hear([phrase], isFinal: false);
      heard.hear(['s'], isFinal: false);
      heard.hear(['s'], isFinal: true);
      expect(heard.text, phrase);
      expect(heard.requiresReview, isFalse);
    }
    expect(parseVoiceCommand('s').intent, VoiceIntent.unclear);
  });

  test('conflicting destinations require review', () {
    final heard = VoiceTranscript()..hear(['open stock count', 'open stock picks'], isFinal: true);
    expect(heard.requiresReview, isTrue);
    // A spoken code may go on after a short pause, so it waits briefly.
    expect(voiceWaitAfter('001234'), lessThan(const Duration(seconds: 2)));
  });

  /// What is kept after hearing each (milliseconds since the last, text).
  String hear(List<(int, String)> results) {
    var now = DateTime(2026);
    final heard = VoiceTranscript(now: () => now);
    for (final (after, text) in results) {
      now = now.add(Duration(milliseconds: after));
      heard.hear([text], isFinal: false);
    }
    return heard.text;
  }

  test('keeps the words from before a short pause', () {
    expect(hear([(0, 'add'), (200, 'add five'), (900, 'basmati'), (200, 'basmati rice')]), 'add five basmati rice');
    expect(hear([(0, 'change basmati rice'), (300, 'quantity'), (200, 'quantity to ten')]),
        'change basmati rice quantity to ten');
    expect(hear([(0, 'add'), (900, 'five'), (900, 'rice')]), 'add five rice');
  });

  test('a corrected guess replaces the words, even after a delay', () {
    expect(hear([(0, 'at five'), (200, 'add five')]), 'add five');
    expect(hear([(0, 'open stop pick'), (1000, 'open stock pick')]), 'open stock pick');
    expect(hear([(0, 'stockpick'), (1000, 'stock pick')]), 'stock pick');
    expect(hear([(0, 'add five'), (900, 'rice'), (300, 'add five rice')]), 'add five rice');
  });

  test('whole-recording revisions replace partials and keep earlier recordings', () {
    var now = DateTime(2026);
    final heard = VoiceTranscript(now: () => now);
    heard.hear(['add five'], isFinal: true, wholeRecording: true);
    heard.hear(['red kidney beans'], isFinal: false, wholeRecording: true);
    now = now.add(const Duration(seconds: 1));

    heard.hear(['basmati rice'], isFinal: false, wholeRecording: true);
    expect(heard.text, 'add five basmati rice');
    expect(heard.hasUnfinalized, isTrue);

    heard.hear(['basmati rice'], isFinal: true, wholeRecording: true);
    expect(heard.text, 'add five basmati rice');
    expect(heard.hasUnfinalized, isFalse);
    expect(heard.requiresReview, isFalse);
  });

  test('joins recordings, and uses another guess only when the best makes no sense', () {
    final heard = VoiceTranscript();
    heard.hear(['add five'], isFinal: true);
    heard.hear(['basmati rice'], isFinal: true);
    expect(heard.text, 'add five basmati rice');

    expect((VoiceTranscript()..hear(['hoop and stork', 'open stock pick'], isFinal: true)).text, 'open stock pick');
    expect((VoiceTranscript()..hear(['add five rice', 'add nine rice'], isFinal: true)).text, 'add five rice');
  });

  test('conflicting or lower-ranked predictions require review', () {
    final different = VoiceTranscript()..hear(['add five rice', 'add nine rice'], isFinal: true);
    expect(different.text, 'add five rice');
    expect(different.requiresReview, isTrue);
    final fallback = VoiceTranscript()..hear(['unintelligible', 'open stock pick'], isFinal: true);
    expect(fallback.requiresReview, isTrue);
    final same = VoiceTranscript()..hear(['add 5 rice', 'add five rice'], isFinal: true);
    expect(same.requiresReview, isFalse);
    final partial = VoiceTranscript()..hear(['add five rice'], isFinal: false);
    partial.hear([], isFinal: true);
    expect(partial.hasUnfinalized, isTrue);
  });

  test('understands misheard command words', () {
    for (final (said, intent, target, value) in [
      ('open stock pic', VoiceIntent.navigate, '/stock-picks', null),
      ('Stock pic', VoiceIntent.navigate, '/stock-picks', null),
      ('open stop peak', VoiceIntent.navigate, '/stock-picks', null),
      ('create new stock pig', VoiceIntent.create, '/stock-picks', null),
      ('open stock account', VoiceIntent.navigate, '/stock-counts', null),
      ('safe stock pic', VoiceIntent.save, '', null),
      ('at five basmati rice', VoiceIntent.add, 'basmati rice', 5.0),
      ('add to basmati rice', VoiceIntent.add, 'basmati rice', 2.0),
      ('reduce basmati rice by tree', VoiceIntent.decreaseQty, 'basmati rice', 3.0),
      ('change basmati rice quality to tan', VoiceIntent.setQty, 'basmati rice', 10.0),
    ]) {
      final command = parseVoiceCommand(said);
      expect((command.intent, command.target, command.value), (intent, target, value), reason: said);
    }
  });

  test('never corrects an item name', () {
    expect(parseVoiceCommand('search for stock pic').target, 'stock pic');
    expect(parseVoiceCommand('remove stock pictures').target, 'stock pictures');
    expect(parseVoiceCommand('add two tree food').target, 'tree food');
    expect(parseVoiceCommand('add free gift').intent, VoiceIntent.unclear);
    expect(parseVoiceCommand('add salt').intent, VoiceIntent.unclear);
  });

  test('waits only when more words could change the command', () {
    expect(voiceWaitAfter('undo'), Duration.zero);
    expect(voiceWaitAfter('open settings'), Duration.zero);
    expect(voiceWaitAfter('add five basmati'), greaterThan(Duration.zero));
    expect(voiceWaitAfter('add five'), greaterThan(voiceWaitAfter('add five basmati')));
  });

  test('waits for a number or a search after a short pause', () {
    // "Open stock pick" may be followed by the number to find.
    expect(voiceWaitAfter('open stock pick'), greaterThan(Duration.zero));
    expect(voiceWaitAfter('open product'), greaterThan(Duration.zero));
    // A number can go on after a pause: "twenty … five".
    expect(voiceWaitAfter('set basmati quantity to twenty'), greaterThan(voiceWaitAfter('add five basmati')));
    expect(voiceWaitAfter('open stock pick 12'), greaterThan(voiceWaitAfter('open product harry')));
    expect(voiceWaitAfter('one two'), greaterThan(Duration.zero));
    expect(voiceWaitAfter('harry potter'), Duration.zero);
  });

  test('joins a number split by a pause into one', () {
    final clock = _Clock();
    final heard = VoiceTranscript(now: clock.now);
    heard.hear(['add 2'], isFinal: false);
    clock.advance(const Duration(milliseconds: 900));
    heard.hear(['5 of harry potter'], isFinal: true);
    final command = parseVoiceCommand(heard.text);
    expect(command.intent, VoiceIntent.add);
    expect(command.value, 25);
    expect(command.target, 'harry potter');
  });

  test('keeps what to find after a paused page name', () {
    final heard = VoiceTranscript();
    heard.hear(['open stock pick'], isFinal: true);
    heard.hear(['one two three'], isFinal: true);
    final command = parseVoiceCommand(heard.text);
    expect(command.intent, VoiceIntent.find);
    expect(command.target, '/stock-picks');
    expect(command.query, '123');
  });

  test('a number alone is offered as a product, a pick or a count', () {
    final heard = VoiceTranscript()..hear(['open 123'], isFinal: true);
    expect(heard.requiresReview, isTrue);
    expect(heard.predictions, ['open product 123', 'open stock pick 123', 'open stock count 123']);
    expect(heard.predictions.length, lessThanOrEqualTo(5));
  });
}

class _Clock {
  var _at = DateTime(2027);
  DateTime now() => _at;
  void advance(Duration d) => _at = _at.add(d);
}
