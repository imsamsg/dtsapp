import 'dart:async';
import 'dart:typed_data';

import 'package:dtsretail_app/core/voice/voice_speech.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

class _SystemSpeech extends Fake implements SpeechToText {
  int initializations = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #initialize) {
      initializations++;
      return Future<bool>.value(false);
    }
    return super.noSuchMethod(invocation);
  }
}

class _Tts extends Fake implements FlutterTts {
  final calls = <Symbol>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation.memberName);
    return Future<dynamic>.value();
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const channel = MethodChannel('dtsretail/tinyasr');
  const codec = StandardMethodCodec();

  late _SystemSpeech systemSpeech;
  late _Tts tts;
  late VoiceSpeech speech;
  late List<String> events;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    systemSpeech = _SystemSpeech();
    tts = _Tts();
    speech = VoiceSpeech(tinyAsrEnabled: true, speech: systemSpeech, tts: tts);
    events = [];
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    channel.setMethodCallHandler(null);
    debugDefaultTargetPlatformOverride = null;
  });

  Future<bool> start({String accent = 'en-SG'}) => speech.start(
        accent: accent,
        onText: (results, isFinal) => events.add('${results.single}:$isFinal'),
        onLevel: (level) => events.add('level:$level'),
        onError: events.add,
        onDone: () => events.add('done'),
      );

  Future<void> sendEvent(int id, String kind, [Map<String, Object> data = const {}]) =>
      messenger.handlePlatformMessage(
        channel.name,
        codec.encodeMethodCall(MethodCall('event', {'id': id, 'kind': kind, ...data})),
        (ByteData? _) {},
      );

  test('routes Android English hints and returns final speech after stop', () async {
    late int id;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'start') {
        id = call.arguments['id'] as int;
        expect(call.arguments['phrases'], contains('change quantity to'));
        return true;
      }
      expect(call.arguments['id'], id);
      return null;
    });
    speech.configureContext('/stock-picks/123');

    expect(await start(accent: 'en_SG'), isTrue);
    await sendEvent(id, 'level', {'level': 6.0});
    await sendEvent(id, 'text', {'text': 'open stock', 'final': false});
    await speech.stop();
    await sendEvent(id, 'text', {'text': 'open stock picks', 'final': true});
    await sendEvent(id, 'done');
    await sendEvent(id, 'done');
    await sendEvent(id, 'text', {'text': 'stale', 'final': true});

    expect(calls, ['start', 'stop']);
    expect(events, ['level:6.0', 'open stock:false', 'open stock picks:true', 'done']);
    expect(systemSpeech.initializations, 0);
  });

  test('uses system speech if TinyASR declines before capturing', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'start');
      return false;
    });
    expect(await start(), isFalse);
    expect(systemSpeech.initializations, 1);
  });

  test('uses system speech if TinyASR is unavailable', () async {
    expect(await start(), isFalse);
    expect(systemSpeech.initializations, 1);
  });

  test('bypasses TinyASR outside enabled Android English capture', () async {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return true;
    });

    expect(await start(accent: 'fr-FR'), isFalse);
    speech = VoiceSpeech(speech: systemSpeech, tts: tts, tinyAsrEnabled: false);
    expect(await start(), isFalse);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    speech = VoiceSpeech(speech: systemSpeech, tts: tts, tinyAsrEnabled: true);
    expect(await start(), isFalse);

    expect(calls, isEmpty);
    expect(systemSpeech.initializations, 3);
  });

  test('does not open system speech after a capture error', () async {
    late int id;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'start');
      id = call.arguments['id'] as int;
      return true;
    });
    expect(await start(), isTrue);
    await sendEvent(id, 'error', {'message': 'TinyASR interrupted'});
    await sendEvent(id, 'done');

    expect(events, ['TinyASR interrupted']);
    expect(systemSpeech.initializations, 0);
  });

  test('releases uncertain capture after a channel error without fallback', () async {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'start') throw PlatformException(code: 'capture_error');
      return null;
    });

    await expectLater(start(), throwsA(isA<PlatformException>()));
    expect(calls, ['start', 'cancel']);
    expect(systemSpeech.initializations, 0);
  });

  test('ignores cancelled events and awaits release before system recognition', () async {
    final cancelRequested = Completer<void>();
    final release = Completer<void>();
    late int id;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'start') {
        id = call.arguments['id'] as int;
        return true;
      }
      expect(call.method, 'cancel');
      expect(call.arguments['id'], id);
      cancelRequested.complete();
      await release.future;
      return null;
    });

    expect(await start(), isTrue);
    final replacement = start(accent: 'fr-FR');
    await cancelRequested.future;
    await sendEvent(id, 'text', {'text': 'late', 'final': true});
    expect(events, isEmpty);
    expect(systemSpeech.initializations, 0);
    release.complete();
    expect(await replacement, isFalse);
    expect(systemSpeech.initializations, 1);
  });

  test('awaits recorder release before speaking', () async {
    final cancelRequested = Completer<void>();
    final release = Completer<void>();
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'start') return true;
      expect(call.method, 'cancel');
      cancelRequested.complete();
      await release.future;
      return null;
    });

    expect(await start(), isTrue);
    final speaking = speech.speak('Ready');
    await cancelRequested.future;
    expect(tts.calls, isNot(contains(#speak)));
    release.complete();
    await speaking;
    expect(tts.calls, contains(#speak));
  });
}
