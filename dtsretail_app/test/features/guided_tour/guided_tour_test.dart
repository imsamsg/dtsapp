import 'package:dtsretail_app/app/theme/app_theme.dart';
import 'package:dtsretail_app/features/guided_tour/guided_tour.dart';
import 'package:dtsretail_app/features/guided_tour/tour_targets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _page() => ProviderScope(
  child: MaterialApp(
    theme: appThemeLight,
    home: GuidedTourHost(
      child: TourTargetScope(
        enabled: true,
        child: Scaffold(
          body: Column(
            children: [
              for (final id in TourTargetId.values)
                TourTarget(
                  id: id,
                  child: SizedBox(height: 40, child: Text(id.name)),
                ),
            ],
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('offers the tour once, walks every step and remembers it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(_page());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('guided_tour_welcome')), findsOneWidget);
    await tester.tap(find.byKey(const Key('guided_tour_start')));
    await tester.pumpAndSettle();

    for (var i = 0; i < tourSteps.length; i++) {
      expect(find.text('STEP ${i + 1} OF ${tourSteps.length}'), findsOneWidget);
      expect(find.text(tourSteps[i].title), findsWidgets);
      await tester.tap(find.byKey(const Key('guided_tour_next')));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const Key('guided_tour_next')), findsNothing);
    expect((await SharedPreferences.getInstance()).getBool('guided_tour_done_v1'), isTrue);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_page());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('guided_tour_welcome')), findsNothing);
  });

  testWidgets('maybe later closes the tour', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(_page());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('guided_tour_later')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('guided_tour_welcome')), findsNothing);
    expect((await SharedPreferences.getInstance()).getBool('guided_tour_done_v1'), isTrue);
  });

  testWidgets('skips steps whose control is not on screen', (tester) async {
    var finished = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: appThemeLight,
        home: Stack(
          children: [
            TourTargetScope(
              enabled: true,
              child: Scaffold(
                body: TourTarget(id: TourTargetId.scan, child: const Text('scan')),
              ),
            ),
            GuidedTourOverlay(
              steps: tourSteps.where((s) => s.target == TourTargetId.scan).toList(),
              startWithWelcome: false,
              onFinished: () => finished = true,
            ),
          ],
        ),
      ),
    );
    expect(find.text('STEP 1 OF 1'), findsOneWidget);
    expect(find.byKey(const Key('guided_tour_skip')), findsNothing);
    await tester.tap(find.text('Done'));
    expect(finished, isTrue);
  });
}
