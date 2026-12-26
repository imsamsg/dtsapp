import 'package:dtsretail_app/shared/widgets/keyboard_dismisser.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FocusNode focus;
  late int taps;

  Future<void> pump(WidgetTester tester) async {
    focus = FocusNode();
    taps = 0;
    addTearDown(focus.dispose);
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const KeyboardHidingScrollBehavior(),
        builder: (_, child) => KeyboardDismisser(child: child!),
        home: Scaffold(
          body: Column(
            children: [
              TextField(focusNode: focus),
              TextButton(onPressed: () => taps++, child: const Text('Add')),
              Expanded(child: ListView(children: [for (var i = 0; i < 30; i++) SizedBox(height: 60, child: Text('row $i'))])),
              const SizedBox(key: Key('bottom'), height: 50),
            ],
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('hide_keyboard')), findsNothing);
    await tester.tap(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
  }

  testWidgets('the bar sits between the screen and the keyboard and hides it', (tester) async {
    await pump(tester);
    final bar = tester.getRect(find.byKey(const Key('hide_keyboard')));
    expect(bar.bottom, lessThanOrEqualTo(500));
    expect(tester.getRect(find.byKey(const Key('bottom'))).bottom, 500 - KeyboardDismisser.barHeight);
    await tester.tap(find.byKey(const Key('hide_keyboard')));
    await tester.pump();
    expect(focus.hasFocus, isFalse);
  });

  testWidgets('a tap on an empty spot hides it, a tap on a button still works', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Add'));
    await tester.pump();
    expect(taps, 1);
    expect(focus.hasFocus, isTrue);
    await tester.tapAt(tester.getCenter(find.text('row 1')));
    await tester.pump();
    expect(focus.hasFocus, isFalse);
  });

  testWidgets('scrolling hides it', (tester) async {
    await pump(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -100));
    await tester.pump();
    expect(focus.hasFocus, isFalse);
  });
}
