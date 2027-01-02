import 'dart:convert';
import 'package:dtsretail_app/features/quick_add/presentation/quick_add_doc_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support.dart';

void main() {
  testWidgets('the floating button shows the kept document, opens it and can be hidden', (tester) async {
    SharedPreferences.setMockInitialValues({
      'quick_add.pin.BAS.BAS1': jsonEncode({'type': 'pick', 'docNo': 'IP1', 'warehouse': 'MAIN', 'items': 3}),
      'quick_add.recent.BAS.BAS1': jsonEncode([
        {'type': 'pick', 'docNo': 'IP1', 'warehouse': 'MAIN', 'items': 3},
      ]),
    });
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(
            body: SizedBox.expand(),
            floatingActionButton: QuickAddDocButton(),
            floatingActionButtonLocation: quickAddTabLocation,
          ),
        ),
        GoRoute(path: '/stock-picks/:c/:b/:id', builder: (_, s) => Text('pick ${s.pathParameters['id']}')),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(overrides: overrides(FakeServer()), child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pumpAndSettle();

    // Small at first: a tab on the right edge with the item count.
    final tab = find.byKey(const Key('quick_add_fab_tab'));
    expect(tab, findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('IP1'), findsNothing);
    final rect = tester.getRect(tab);
    expect(rect.right, 800);
    expect(rect.width, 44);
    expect(rect.center.dy, greaterThan(150));
    expect(rect.center.dy, lessThan(450));

    // Touch opens it to its full width.
    await tapAndSettle(tester, tab);
    expect(find.text('IP1'), findsOneWidget);
    expect(find.text('Pick · MAIN'), findsOneWidget);
    expect(find.byIcon(Icons.push_pin), findsOneWidget);
    expect(tester.getRect(find.byKey(const Key('quick_add_fab'))).width, greaterThan(150));

    await tester.tap(find.text('IP1'));
    await tester.pumpAndSettle();
    expect(find.text('pick IP1'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('IP1'), findsNothing);
    await tapAndSettle(tester, find.byKey(const Key('quick_add_fab_tab')));
    await tapAndSettle(tester, find.byTooltip('Recent documents'));
    await tapAndSettle(tester, find.text('Hide until next Quick Add'));
    expect(find.byKey(const Key('quick_add_fab_tab')), findsNothing);
    expect(find.text('IP1'), findsNothing);
  });
}
