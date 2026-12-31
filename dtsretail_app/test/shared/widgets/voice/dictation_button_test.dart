import 'package:dtsretail_app/app/theme/app_theme.dart';
import 'package:dtsretail_app/core/voice/voice_speech.dart';
import 'package:dtsretail_app/shared/widgets/app_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Speech extends VoiceSpeech {
  void Function(List<String>, bool)? hear;
  void Function()? done;
  void Function(String)? error;
  bool tiny = false;

  @override
  bool get usingTinyAsr => tiny;
  int stops = 0;
  int cancels = 0;

  @override
  Future<bool> start({
    String accent = '',
    required void Function(List<String>, bool) onText,
    required void Function(double) onLevel,
    required void Function(String) onError,
    required void Function() onDone,
  }) async {
    hear = onText;
    done = onDone;
    error = onError;
    return true;
  }

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> cancel() async => cancels++;
}

void main() {
  Future<(TextEditingController, List<String>)> pump(WidgetTester tester, _Speech speech) async {
    SharedPreferences.setMockInitialValues({});
    final controller = TextEditingController();
    final submitted = <String>[];
    await tester.pumpWidget(ProviderScope(
      overrides: [voiceSpeechProvider.overrideWithValue(speech)],
      child: MaterialApp(
        theme: appThemeLight,
        home: Scaffold(body: AppSearchField(hint: 'Search', controller: controller, onSubmitted: submitted.add)),
      ),
    ));
    return (controller, submitted);
  }

  testWidgets('fills the box with what is said, then searches', (tester) async {
    final speech = _Speech();
    final (controller, submitted) = await pump(tester, speech);

    await tester.tap(find.byKey(const Key('dictation_start')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dictation_stop')), findsOneWidget);
    expect(find.byKey(const Key('dictation_start')), findsNothing);

    speech.hear!(['world'], false);
    await tester.pump();
    expect(controller.text, 'world');
    expect(submitted, isEmpty);

    speech.hear!(['world atlas'], true);
    await tester.pumpAndSettle();
    expect(controller.text, 'world atlas');
    expect(submitted, ['world atlas']);
    expect(find.byKey(const Key('dictation_start')), findsOneWidget);
  });

  testWidgets('stop in the same place ends listening and keeps the words', (tester) async {
    final speech = _Speech();
    final (controller, submitted) = await pump(tester, speech);

    await tester.tap(find.byKey(const Key('dictation_start')));
    await tester.pumpAndSettle();
    speech.hear!(['night train'], false);
    await tester.pump();
    final start = tester.getCenter(find.byKey(const Key('dictation_stop')));

    await tester.tap(find.byKey(const Key('dictation_stop')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(speech.stops, 1);
    expect(controller.text, 'night train');
    expect(submitted, ['night train']);
    expect(tester.getCenter(find.byKey(const Key('dictation_start'))), start);
  });

  testWidgets('a previous done callback cannot end the next recording', (tester) async {
    final speech = _Speech();
    final (_, submitted) = await pump(tester, speech);

    await tester.tap(find.byKey(const Key('dictation_start')));
    await tester.pumpAndSettle();
    final previousDone = speech.done!;
    speech.hear!(['first'], true);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('dictation_start')));
    await tester.pumpAndSettle();
    previousDone();
    await tester.pump(const Duration(milliseconds: 650));

    expect(find.byKey(const Key('dictation_stop')), findsOneWidget);
    speech.hear!(['second'], true);
    await tester.pumpAndSettle();
    expect(submitted, ['first', 'second']);
  });

  testWidgets('leaving the app cancels dictation without submitting partial words', (tester) async {
    final speech = _Speech();
    final (controller, submitted) = await pump(tester, speech);

    await tester.tap(find.byKey(const Key('dictation_start')));
    await tester.pumpAndSettle();
    final interruptedResult = speech.hear!;
    interruptedResult(['partial words'], false);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    interruptedResult(['late final'], true);
    await tester.pumpAndSettle();

    expect(speech.cancels, 1);
    expect(controller.text, 'partial words');
    expect(submitted, isEmpty);
    expect(find.byKey(const Key('dictation_start')), findsOneWidget);
  });

  testWidgets('TinyASR interrupted partial never submits a search', (tester) async {
    final speech = _Speech()..tiny = true;
    final (controller, submitted) = await pump(tester, speech);

    await tester.tap(find.byKey(const Key('dictation_start')));
    await tester.pumpAndSettle();
    speech.hear!(['partial barcode'], false);
    speech.error!('speech_timeout');
    speech.done!();
    await tester.pumpAndSettle();
    expect(controller.text, 'partial barcode');
    expect(submitted, isEmpty);
    expect(find.byKey(const Key('dictation_start')), findsOneWidget);
  });

  testWidgets('no microphone without a box to fill', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: AppSearchField(hint: 'Search'))));
    expect(find.byKey(const Key('dictation_start')), findsNothing);
  });
}
