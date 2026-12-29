import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dtsretail_app/app/theme/app_theme.dart';
import 'package:dtsretail_app/core/voice/voice_command.dart';
import 'package:dtsretail_app/core/voice/voice_settings.dart';
import 'package:dtsretail_app/features/guided_tour/guided_tour.dart';
import 'package:dtsretail_app/features/guided_tour/tour_targets.dart';
import 'package:dtsretail_app/shared/widgets/voice/voice_guide.dart';
import 'package:dtsretail_app/shared/widgets/voice/voice_settings_card.dart';

/// Stands in for the overview, signed in as [login].
Widget _overview(String login) => ProviderScope(
  key: UniqueKey(),
  overrides: [voiceAccountProvider.overrideWithValue(login)],
  child: MaterialApp(
    theme: appThemeLight,
    home: Consumer(
      builder: (context, ref, _) => GuidedTourHost(
        afterFirstVisit: () => offerVoiceGuide(context, ref),
        child: TourTargetScope(
          enabled: true,
          child: Scaffold(body: TourTarget(id: TourTargetId.scan, child: const Text('scan'))),
        ),
      ),
    ),
  ),
);

final _next = find.byKey(const Key('voice_guide_next'));
final _guide = find.byType(VoiceGuideDialog);

void main() {
  testWidgets('shows once per login, and turning voice on there is saved', (tester) async {
    SharedPreferences.setMockInitialValues({'guided_tour_done_v1': true});
    await tester.pumpWidget(_overview('SAM'));
    await tester.pumpAndSettle();
    expect(_guide, findsOneWidget);

    await tester.tap(find.byKey(const Key('voice_guide_switch')));
    await tester.pumpAndSettle();
    await tester.tap(_next);
    await tester.pumpAndSettle();
    expect(find.text('Hold for 2 seconds, then speak'), findsOneWidget);
    await tester.tap(_next);
    await tester.pumpAndSettle();
    expect(find.textContaining('Voice is off'), findsNothing);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(_guide, findsNothing);
    expect((await SharedPreferences.getInstance()).getBool('bnext.voice.SAM.enabled'), isTrue);

    await tester.pumpWidget(_overview('SAM'));
    await tester.pumpAndSettle();
    expect(_guide, findsNothing);

    await tester.pumpWidget(_overview('KIM'));
    await tester.pumpAndSettle();
    expect(_guide, findsOneWidget);
  });

  testWidgets('waits for the first-visit tour, and skipping leaves voice off', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(_overview('SAM'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('guided_tour_welcome')), findsOneWidget);
    expect(_guide, findsNothing);

    await tester.tap(find.byKey(const Key('guided_tour_later')));
    await tester.pumpAndSettle();
    expect(_guide, findsOneWidget);
    await tester.tap(find.byKey(const Key('voice_guide_skip')));
    await tester.pumpAndSettle();
    expect(_guide, findsNothing);
    expect((await SharedPreferences.getInstance()).getBool('bnext.voice.SAM.enabled'), isNull);
  });

  testWidgets('opens again from Settings, and fits a small phone with large text', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [voiceAccountProvider.overrideWithValue('SAM')],
        child: MaterialApp(
          theme: appThemeLight,
          home: const Scaffold(body: SingleChildScrollView(child: VoiceSettingsCard())),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('voice_guide_again')));
    await tester.pumpAndSettle();
    await tester.tap(_next);
    await tester.pumpAndSettle();
    await tester.tap(_next);
    await tester.pumpAndSettle();
    expect(find.textContaining('Voice is off'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('every phrase the guide teaches is understood', () {
    for (final (_, phrase) in voiceGuidePhrases) {
      expect(parseVoiceCommand(phrase).intent, isNot(VoiceIntent.unclear), reason: phrase);
    }
  });
}
