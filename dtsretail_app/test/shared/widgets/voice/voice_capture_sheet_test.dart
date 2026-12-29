import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/core/voice/voice_speech.dart';
import 'package:dtsretail_app/shared/widgets/voice/voice_capture_sheet.dart';

class _FakeSpeech extends VoiceSpeech {
  final accents = <String>[];
  late void Function(List<String>, bool) hear;
  late void Function(String) fail;
  late void Function() done;

  @override
  Future<bool> start({
    String accent = '',
    required void Function(List<String>, bool) onText,
    required void Function(double) onLevel,
    required void Function(String) onError,
    required void Function() onDone,
  }) async {
    accents.add(accent);
    hear = onText;
    fail = onError;
    done = onDone;
    return true;
  }

  @override
  Future<void> stop() async {}
  @override
  Future<void> cancel() async {}
}

void main() {
  late _FakeSpeech speech;
  String? result;
  String? savedAccent;

  Future<void> open(WidgetTester tester) async {
    speech = _FakeSpeech();
    result = savedAccent = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await showModalBottomSheet<String>(
                context: context,
                isScrollControlled: true,
                builder: (_) =>
                    VoiceCaptureSheet(speech: speech, accent: 'en-SG', onAccentChanged: (a) => savedAccent = a),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('goes on listening after a pause and joins what was said', (tester) async {
    await open(tester);
    speech.hear(['add five'], true);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Keep talking, or wait a moment.'), findsOneWidget);
    speech.hear(['basmati'], false);
    await tester.pump(const Duration(seconds: 3));
    speech.hear(['basmati rice'], true);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('add five basmati rice'), findsOneWidget);
    expect(result, isNull);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(result, 'add five basmati rice');
  });

  testWidgets('runs a complete command straight away', (tester) async {
    await open(tester);
    speech.hear(['open stock pic'], true);
    await tester.pumpAndSettle();
    expect(result, 'open stock pic');
    expect(speech.accents, ['en-SG']);
  });

  testWidgets('silence or an error while waiting keeps the words already heard', (tester) async {
    await open(tester);
    speech.hear(['add five rice'], true);
    await tester.pump();
    speech.fail('error_no_match');
    await tester.pumpAndSettle();
    expect(result, 'add five rice');
  });

  testWidgets('falls back to the phone language when the accent is not supported', (tester) async {
    await open(tester);
    speech.fail('error_language_not_supported');
    await tester.pumpAndSettle();
    expect(speech.accents, ['en-SG', '']);
    expect(savedAccent, isNull);
    speech.done();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(result, '');
  });

  testWidgets('changing the accent starts again with it', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('voice_sheet_accent')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('India'));
    await tester.pumpAndSettle();
    expect(savedAccent, 'en-IN');
    expect(speech.accents, ['en-SG', 'en-IN']);
    expect(find.text('Accent: India'), findsOneWidget);
    speech.hear(['undo'], true);
    await tester.pumpAndSettle();
    expect(result, 'undo');
  });

  testWidgets('closes with the accent menu open when the app is left', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('voice_sheet_accent')));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(find.byType(VoiceCaptureSheet), findsNothing);
  });
}
