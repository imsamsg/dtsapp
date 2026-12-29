import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/core/voice/voice_command.dart';
import 'package:dtsretail_app/core/voice/voice_match.dart';

void main() {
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
  test('invalid and compound commands fail closed', () {
    for (final text in ['save and approve', 'remove all items', 'add five rice and ten oil',
      'add rice quantity negative two', 'add rice quantity', 'change qty to ten',
      'open unknown', 'approve random item']) {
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
}
