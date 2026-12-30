import 'dart:async';
import 'package:dtsretail_app/core/voice/voice_speech.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses the recognizer name for the accent', () async {
    expect(await voiceLocaleFor('en-SG', () async => ['en_US', 'en_SG']), 'en_SG');
  });

  test('starts with the accent as it is when the list never answers', () async {
    final never = Completer<List<String>>();
    final locale = await voiceLocaleFor('en-SG', () => never.future, timeout: const Duration(milliseconds: 20));
    expect(locale, 'en-SG');
  });

  test('keeps the accent when the list fails or lacks it', () async {
    expect(await voiceLocaleFor('en-SG', () async => throw Exception('no list')), 'en-SG');
    expect(await voiceLocaleFor('en-SG', () async => ['en_US']), 'en-SG');
    expect(await voiceLocaleFor('', () async => ['en_US']), '');
  });
}
