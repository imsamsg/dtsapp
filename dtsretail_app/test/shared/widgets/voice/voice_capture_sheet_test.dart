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
    expect(result, isNull);
    expect(find.text('Add item · basmati rice · 5'), findsOneWidget);
    await tester.tap(find.text('Proceed'));
    await tester.pumpAndSettle();
    expect(result, 'add five basmati rice');
  });

  testWidgets('a split plural opens the intended list', (tester) async {
    await open(tester);
    speech.hear(['open stock pick'], false);
    await tester.pump();
    expect(result, isNull);
    speech.hear(['s'], true);
    await tester.pump();
    // Waits briefly in case a number to find follows, then opens the list.
    expect(result, isNull);
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();
    expect(result, 'open stock pick');
    // Keeps listening for a number to find, with the same accent.
    expect(speech.accents, everyElement('en-SG'));
  });

  testWidgets('different stock destinations require selection', (tester) async {
    await open(tester);
    speech.hear(['open stock picks', 'open stock count'], true);
    await tester.pumpAndSettle();
    expect(result, isNull);
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('voice_prediction_open stock count')), matching: find.text('Use')));
    await tester.pumpAndSettle();
    expect(result, 'open stock count');
  });

  testWidgets('a corrected command waits for review', (tester) async {
    await open(tester);
    speech.hear(['open stock pic'], true);
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.text('Open · stock picks'), findsOneWidget);
    await tester.tap(find.text('Proceed'));
    await tester.pumpAndSettle();
    expect(result, 'open stock pic');
    // Keeps listening for a number to find, with the same accent.
    expect(speech.accents, everyElement('en-SG'));
  });

  testWidgets('silence or an error while waiting keeps the words already heard', (tester) async {
    await open(tester);
    speech.hear(['add five rice'], true);
    await tester.pump();
    speech.fail('error_no_match');
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.text('Add item · rice · 5'), findsOneWidget);
    await tester.tap(find.text('Proceed'));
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
    expect(result, isNull);
    await tester.tap(find.text('Proceed'));
    await tester.pumpAndSettle();
    expect(result, 'undo');
  });

  testWidgets('conflicting numbers are reviewed and can be recaptured', (tester) async {
    await open(tester);
    speech.hear(['add five rice', 'add nine rice'], true);
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.text('Not clear. Review the command or try again.'), findsOneWidget);
    await tester.tap(find.text('Speak again'));
    await tester.pumpAndSettle();
    speech.hear(['add qty 9 rice'], true);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Add item · rice · 9'), findsOneWidget);
    await tester.tap(find.text('Proceed'));
    await tester.pumpAndSettle();
    expect(result, 'add qty 9 rice');
  });

  testWidgets('a partial result followed by a timeout is never submitted', (tester) async {
    await open(tester);
    speech.hear(['change rice quantity to five'], false);
    speech.done();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.text('Not clear. Review the command or try again.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'change rice quantity to nine');
    await tester.pump();
    expect(find.text('Set quantity · rice · 9'), findsOneWidget);
    await tester.tap(find.text('Proceed'));
    await tester.pumpAndSettle();
    expect(result, 'change rice quantity to nine');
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

  testWidgets('a number said after a pause joins the page to find', (tester) async {
    await open(tester);
    speech.hear(['open stock pick'], true);
    await tester.pump(const Duration(milliseconds: 600));
    expect(result, isNull);
    speech.hear(['one two'], false);
    await tester.pump(const Duration(milliseconds: 300));
    speech.hear(['one two three'], true);
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();
    expect(result, 'open stock pick one two three');
  });

  testWidgets('a predicted command can be used while still listening', (tester) async {
    await open(tester);
    speech.hear(['add five basmati'], false);
    await tester.pump();
    expect(find.byKey(const Key('voice_prediction_live')), findsOneWidget);
    expect(find.text('Add item · basmati · 5'), findsOneWidget);
    await tester.tap(find.text('Use'));
    await tester.pumpAndSettle();
    expect(result, 'add five basmati');
  });

  testWidgets('each of several predictions has its own Use button', (tester) async {
    await open(tester);
    speech.hear(['add five rice', 'add nine rice'], true);
    await tester.pumpAndSettle();
    expect(find.text('Use'), findsNWidgets(2));
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('voice_prediction_add nine rice')), matching: find.text('Use')));
    await tester.pumpAndSettle();
    expect(result, 'add nine rice');
  });

  testWidgets('Speak again while listening clears the words and listens afresh', (tester) async {
    await open(tester);
    speech.hear(['add fife'], false);
    await tester.pump();
    await tester.tap(find.byKey(const Key('voice_speak_again')));
    await tester.pumpAndSettle();
    expect(find.text('add fife'), findsNothing);
    expect(speech.accents.length, 2);
  });

  testWidgets('a number alone offers product, pick and count to choose from', (tester) async {
    await open(tester);
    speech.hear(['open 123'], true);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.text('Find product · 123'), findsOneWidget);
    expect(find.text('Find stock pick · 123'), findsOneWidget);
    expect(find.text('Find stock count · 123'), findsOneWidget);
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('voice_prediction_open stock count 123')), matching: find.text('Use')));
    await tester.pumpAndSettle();
    expect(result, 'open stock count 123');
  });
}

