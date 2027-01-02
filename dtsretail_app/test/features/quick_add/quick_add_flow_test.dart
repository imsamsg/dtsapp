import 'dart:convert';
import 'package:dtsretail_app/features/product/presentation/widgets/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support.dart';

const _pinKey = 'quick_add.pin.BAS.BAS1';

void _prefs([Map<String, Object> more = const {}]) =>
    SharedPreferences.setMockInitialValues({'guided_tour_done_v1': true, ...more});

String _pin(String type, String docNo, [String? shelf]) =>
    jsonEncode({'type': type, 'docNo': docNo, 'warehouse': 'MAIN', 'shelf': ?shelf, 'items': 1});

Future<void> _open(WidgetTester tester, FakeServer server) async {
  await pumpQuickAdd(tester, server);
  await tapAndSettle(tester, find.text('Go'));
}

void main() {
  testWidgets('the card Stock button offers the balance and Quick Add', (tester) async {
    _prefs();
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(FakeServer()),
        child: MaterialApp(
          home: Scaffold(body: SizedBox(width: 180, height: 300, child: ProductCard(product: product, onTap: () {}))),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Stock'));
    await tester.pumpAndSettle();

    expect(find.text('Stock balance'), findsOneWidget);
    expect(find.text('Quick Add'), findsOneWidget);
    expect(find.byIcon(Icons.visibility_outlined), findsNothing);
  });

  testWidgets('the stock panel is 80% of the screen and lists active warehouses only', (tester) async {
    _prefs();
    await phone(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(FakeServer()),
        child: MaterialApp(
          home: Scaffold(body: SizedBox(width: 180, height: 300, child: ProductCard(product: product, onTap: () {}))),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Stock'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stock balance'));
    await tester.pumpAndSettle();

    final panel = tester.getRect(find.byKey(const Key('stock_panel')));
    expect(panel.width, 320);
    expect(panel.right, 400);
    expect(find.text('All warehouses'), findsOneWidget);
    expect(find.text('ORCH · Orchard'), findsOneWidget);
    expect(find.textContaining('Recent transactions · '), findsOneWidget);
    expect(find.textContaining('Closed Store'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('stock_panel')), findsNothing);
  });

  testWidgets('a pick can be kept, then the next Quick Add only asks to confirm', (tester) async {
    _prefs();
    final server = FakeServer()
      ..picks['IP1'] = [pickLine(1, 'OTHER', 4)]
      ..picks['IP2'] = [pickLine(1, 'BK1', 2)];
    await _open(tester, server);

    // Newest number first.
    expect(find.text('Add to IP2'), findsOneWidget);
    expect(find.textContaining('Already in this pick: 2'), findsOneWidget);
    await tapAndSettle(tester, find.byKey(const Key('quick_add_keep')));
    await tapAndSettle(tester, find.byKey(const Key('quick_add_submit')));
    expect(find.text('Added 1 to IP2'), findsOneWidget);
    expect((server.picks['IP2']!.single)['qty'], 3);

    await tapAndSettle(tester, find.text('Go'));
    expect(find.text('Add to pick IP2?'), findsOneWidget);
    expect(find.text('Add to'), findsNothing);
    await tapAndSettle(tester, find.text('Add'));
    expect((server.picks['IP2']!.single)['qty'], 4);

    // Switching it off from the full sheet forgets it.
    await tapAndSettle(tester, find.text('Go'));
    await tapAndSettle(tester, find.text('Change document'));
    await tapAndSettle(tester, find.byKey(const Key('quick_add_keep')));
    expect((await SharedPreferences.getInstance()).getString(_pinKey), isNull);
  });

  testWidgets('a kept pick that is gone is dropped and the sheet opens', (tester) async {
    _prefs({_pinKey: _pin('pick', 'IPX')});
    await _open(tester, FakeServer()..picks['IP1'] = []);

    expect(find.text('IPX is no longer open. Choose a document.'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString(_pinKey), isNull);
  });

  testWidgets('with open picks, New pick starts a new one in the chosen warehouse', (tester) async {
    _prefs();
    final server = FakeServer()..picks['IP2'] = [pickLine(1, 'OTHER', 2)];
    await _open(tester, server);

    expect(find.text('Add to IP2'), findsOneWidget);
    await tapAndSettle(tester, find.text('New pick'));
    expect(find.byKey(const Key('quick_add_new_warehouse')), findsOneWidget);
    await tapAndSettle(tester, find.text('Create pick and add'));

    final body = server.sent('POST', 'stock-picks').single.body as Map;
    expect(body['whseCode'], 'MAIN');
    expect(server.sent('PUT'), isEmpty);
  });

  testWidgets('a new pick is created with the one line', (tester) async {
    _prefs();
    final server = FakeServer();
    await _open(tester, server);

    await tapAndSettle(tester, find.text('Create pick and add'));

    final body = server.sent('POST', 'stock-picks').single.body as Map;
    expect(body['whseCode'], 'MAIN');
    expect((body['details'] as List).single['lineNo'], 0);
    expect(find.text('Added 1 to IP9'), findsOneWidget);
  });

  testWidgets('a count needs a shelf; the same shelf asks first and then adds up', (tester) async {
    _prefs({'quick_add.type': 'count'});
    final server = FakeServer()..counts['SC1'] = [countLine('BK1', 4, {'A1': 4}), countLine('OTHER', 2)];
    await _open(tester, server);

    expect(find.text('Choose a shelf'), findsOneWidget);
    await tapAndSettle(tester, find.widgetWithText(ChoiceChip, 'A1'));
    await tapAndSettle(tester, find.byKey(const Key('quick_add_submit')));
    expect(find.text('Already on shelf A1'), findsOneWidget);
    expect(server.sent('PUT'), isEmpty);

    await tapAndSettle(tester, find.text('Add 1 to A1'));
    final lines = (server.sent('PUT').single.body as Map)['details'] as List;
    expect(lines, hasLength(2));
    expect(lines[0]['countQty'], 5);
    expect(lines[0]['shelves'], [{'shelfId': 'A1', 'quantity': 5.0}]);
    expect(lines[1]['countQty'], 2);
    expect(find.text('Added 1 to SC1'), findsOneWidget);
  });

  testWidgets('a new shelf makes a separate shelf entry without asking', (tester) async {
    _prefs({'quick_add.type': 'count'});
    final server = FakeServer()..counts['SC1'] = [countLine('BK1', 4, {'A1': 4})];
    await _open(tester, server);

    await tapAndSettle(tester, find.byKey(const Key('new_shelf')));
    await tester.enterText(find.byKey(const Key('shelf_number')), ' b7 ');
    await tester.pump();
    await tapAndSettle(tester, find.text('Use shelf'));
    await tapAndSettle(tester, find.text('Add to shelf B7'));

    final line = ((server.sent('PUT').single.body as Map)['details'] as List).single;
    expect(line['countQty'], 5);
    expect(line['shelves'], [
      {'shelfId': 'A1', 'quantity': 4.0},
      {'shelfId': 'B7', 'quantity': 1.0},
    ]);
  });

  testWidgets('a kept count still asks before adding to a shelf that has the product', (tester) async {
    _prefs({_pinKey: _pin('count', 'SC1', 'A1')});
    final server = FakeServer()..counts['SC1'] = [countLine('BK1', 4, {'A1': 4})];
    await _open(tester, server);

    expect(find.text('Add to count SC1 · A1?'), findsOneWidget);
    await tapAndSettle(tester, find.text('Add'));
    await tapAndSettle(tester, find.text('Add 1 to A1'));

    expect((server.counts['SC1']!.single)['countQty'], 5);
    expect(find.text('Added 1 to SC1'), findsOneWidget);
  });

  group('adjustment', () {
    setUp(() => _prefs({'quick_add.type': 'adj'}));

    testWidgets('without a draft saves one', (tester) async {
      final server = FakeServer();
      await _open(tester, server);

      expect(find.textContaining('Already in adjustment draft'), findsNothing);
      expect(find.byKey(const Key('adj_discard')), findsNothing);
      await tapAndSettle(tester, find.text('Save draft'));

      final body = server.sent('POST').single.body as Map;
      expect(body['draft'], true);
      expect(body['applyStock'], false);
      expect(body['reason'], 'DAMAGED');
      expect((body['lines'] as List).single, {
        'productCode': 'BK1',
        'productTypeCode': 'BOOK',
        'mode': 'DECREASE',
        'quantity': 1.0,
      });
      expect(find.text('Added 1 to SA1'), findsOneWidget);
    });

    testWidgets('without a draft approves after a confirmation, in one create', (tester) async {
      final server = FakeServer();
      await _open(tester, server);

      await tapAndSettle(tester, find.byKey(const Key('adj_approve')));
      expect(server.sent('POST'), isEmpty);
      await tapAndSettle(tester, find.byKey(const Key('confirm_approve')));

      expect((server.sent('POST').single.body as Map)['draft'], false);
    });

    FakeServer withDraft() => FakeServer()
      ..drafts.add({
        'header': {'docNo': 'SA1', 'whseCode': 'ORCH', 'adjustType': 'DAMAGED', 'docDate': '2026-12-30'},
        'lines': [
          {'prodCode': 'BK1', 'prodTypeCode': 'BOOK', 'adjMode': 'DECREASE', 'qty': 2},
        ],
      });

    testWidgets('with a draft updates it instead of adding again', (tester) async {
      final server = withDraft();
      await _open(tester, server);

      expect(find.textContaining('Already in adjustment draft (ORCH · Damaged · 30 Dec)'), findsOneWidget);
      await tapAndSettle(tester, find.byTooltip('Increase quantity'));
      await tapAndSettle(tester, find.text('Update draft'));

      expect(server.sent('POST'), isEmpty);
      final put = server.sent('PUT').single;
      expect(put.path, '/inventory/stock-adjustments/SA1');
      expect((put.body as Map)['warehouseCode'], 'ORCH');
      expect(((put.body as Map)['lines'] as List).single['quantity'], 3.0);
    });

    testWidgets('with a draft approve saves it first, then approves', (tester) async {
      final server = withDraft();
      await _open(tester, server);

      await tapAndSettle(tester, find.byKey(const Key('adj_approve')));
      await tapAndSettle(tester, find.byKey(const Key('confirm_approve')));

      expect(
        [for (final c in server.calls) if (c.method != 'GET') '${c.method} ${c.path}'],
        ['PUT /inventory/stock-adjustments/SA1', 'POST /inventory/stock-adjustments/SA1/approve'],
      );
    });

    testWidgets('with a draft discard deletes it after asking', (tester) async {
      final server = withDraft();
      await _open(tester, server);

      await tapAndSettle(tester, find.byKey(const Key('adj_discard')));
      await tapAndSettle(tester, find.byKey(const Key('confirm_discard')));

      expect(server.sent('DELETE').single.path, '/inventory/stock-adjustments/SA1');
    });
  });
}
