import 'package:dtsretail_app/shared/widgets/panel_columns.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, double width, Widget child) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
}

Widget _card(int i) => Container(key: ValueKey('card$i'), height: 50.0 + i * 10, color: Colors.white, child: Text('$i'));

Rect _rect(WidgetTester tester, int i) => tester.getRect(find.byKey(ValueKey('card$i')));

void main() {
  testWidgets('cards stack on a phone and pair up on a bigger screen', (tester) async {
    final grid = CardGrid(children: [for (var i = 0; i < 3; i++) _card(i)]);

    await _pump(tester, 390, grid);
    expect(_rect(tester, 1).top, greaterThan(_rect(tester, 0).bottom));
    expect(_rect(tester, 0).width, 390);

    await _pump(tester, 800, grid);
    expect(_rect(tester, 1).top, _rect(tester, 0).top);
    expect(_rect(tester, 1).left, greaterThan(_rect(tester, 0).right));
    // An odd last card keeps its half width.
    expect(_rect(tester, 2).top, greaterThan(_rect(tester, 1).bottom));
    expect(_rect(tester, 2).width, _rect(tester, 0).width);
  });

  testWidgets('a long list keeps every card, its header and its footer', (tester) async {
    for (final width in [390.0, 900.0]) {
      final seen = <int>{};
      await _pump(
        tester,
        width,
        CardListView(
          key: ValueKey(width),
          header: const Text('header'),
          footer: const Text('footer'),
          itemCount: 60,
          itemBuilder: (_, i) {
            seen.add(i);
            return SizedBox(height: 80, child: Text('item $i'));
          },
        ),
      );
      expect(find.text('header'), findsOneWidget);
      expect(seen.length, lessThan(60), reason: 'only what is on screen is built');
      await tester.scrollUntilVisible(find.text('footer'), 300, scrollable: find.byType(Scrollable));
      expect(seen, {for (var i = 0; i < 60; i++) i});
    }
  });

  testWidgets('panels can keep their own order on a phone', (tester) async {
    final panels = PanelColumns(left: [_card(0), _card(2)], right: [_card(1)], single: [_card(0), _card(1), _card(2)]);

    await _pump(tester, 390, panels);
    expect(_rect(tester, 1).top, lessThan(_rect(tester, 2).top));

    await _pump(tester, 800, panels);
    expect(_rect(tester, 1).top, _rect(tester, 0).top);
    expect(_rect(tester, 2).left, _rect(tester, 0).left);
  });
}
