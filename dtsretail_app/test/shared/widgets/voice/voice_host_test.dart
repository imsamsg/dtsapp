import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:dtsretail_app/core/voice/voice_settings.dart';
import 'package:dtsretail_app/core/voice/voice_speech.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/domain/repository/product_repository.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_providers.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick.dart';
import 'package:dtsretail_app/features/stock_pick/domain/entities/stock_pick_line.dart';
import 'package:dtsretail_app/features/stock_pick/domain/repository/stock_pick_repository.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/pages/stock_pick_form_page.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/providers/stock_pick_providers.dart';
import 'package:dtsretail_app/features/stock_pick/presentation/widgets/stock_pick_line_card.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';
import 'package:dtsretail_app/shared/widgets/app_shell.dart';

/// Hears what the test says. With [during], the first start is interrupted
/// by that app state, as a permission prompt or leaving the app would.
class _FakeSpeech extends VoiceSpeech {
  _FakeSpeech({this.during});
  final AppLifecycleState? during;
  void Function(List<String>, bool)? hear;
  bool _asking = false;

  @override
  bool get preparing => _asking;

  @override
  Future<bool> start({
    String accent = '',
    required void Function(List<String>, bool) onText,
    required void Function(double) onLevel,
    required void Function(String) onError,
    required void Function() onDone,
  }) async {
    if (during != null && hear == null) {
      _asking = true;
      WidgetsBinding.instance.handleAppLifecycleStateChanged(during!);
      await Future<void>.delayed(const Duration(seconds: 1));
      _asking = false;
      WidgetsBinding.instance.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    }
    hear = onText;
    return true;
  }

  @override
  Future<void> stop() async {}
  @override
  Future<void> cancel() async {}
  @override
  Future<void> speak(String text) async {}
}

class _Products implements ProductRepository {
  @override
  Future<ProductSearchResult> search({
    required String companyId,
    String? searchString,
    int searchKey = 0,
    int page = 0,
    int size = 20,
    String sortBy = 'productCode',
    String sortDirection = 'asc',
  }) async => const ProductSearchResult(
    items: [
      Product(
        companyId: 'BAS',
        productTypeCode: 'BOOK',
        productCode: 'P002',
        productBarcode: '222',
        productTitle: 'Cooking Oil',
        productBrand: '',
        isEnabled: true,
        isDiscontinued: false,
        priceWithGst: 12,
        priceWithoutGst: 11,
        cost: 6,
        uom: 'EA',
        qtyOnHand: 50,
      ),
    ],
    totalElements: 1,
    totalPages: 1,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _Picks implements StockPickRepository {
  @override
  Future<StockPick> getDetail({
    required String companyId,
    required String branchId,
    required String stockPickId,
  }) async => const StockPick(
    companyId: 'BAS',
    branchId: 'BAS1',
    stockPickId: 'IP001',
    status: 'OPEN',
    whseCode: 'BBPOS',
    stockPickDate: '2026-07-24',
    totalItems: 1,
    totalQty: 3,
    totalNettPrice: 30,
    totalNettCost: 15,
    dateUpdated: '2026-07-24T10:00:00',
    lines: [
      StockPickLine(
        productCode: 'P001',
        productTypeCode: 'BOOK',
        productTitle: 'Basmati Rice',
        priceWithGst: 10,
        cost: 5,
        qty: 3,
      ),
    ],
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _SignedIn extends AuthStateNotifier {
  _SignedIn(super.ref) {
    state = AuthAuthenticated(
      AuthSession(
        loginId: 'SAM',
        firstName: 'Sam',
        lastName: 'Tan',
        fullName: 'Sam Tan',
        companyId: 'BAS',
        branchId: 'BAS1',
        roleName: 'STAFF',
        features: const ['STOCK_PICK'],
        accessToken: 'a',
        refreshToken: 'r',
        accessTokenExpiresAt: DateTime.now().add(const Duration(minutes: 10)),
      ),
    );
  }

  @override
  Future<void> restoreSession() async {}
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// Opens a pick holding 3 Basmati Rice and holds the voice button.
Future<void> _startVoice(WidgetTester tester, _FakeSpeech speech) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        voiceSpeechProvider.overrideWithValue(speech),
        voiceSettingsProvider.overrideWith(
          (ref) => VoiceSettingsController(null)..state = const VoiceSettings(enabled: true),
        ),
        stockPickRepositoryProvider.overrideWithValue(_Picks()),
        productRepositoryProvider.overrideWithValue(_Products()),
        warehousesProvider('BAS').overrideWith(
          (ref) async => const [Warehouse(code: 'BBPOS', description: 'Main Warehouse', branchCode: 'BAS1')],
        ),
        authStateProvider.overrideWith(_SignedIn.new),
      ],
      child: MaterialApp.router(
        routerConfig: GoRouter(
          routes: [
            ShellRoute(
              builder: (_, state, child) => AppShell(currentPath: state.uri.path, child: child),
              routes: [
                GoRoute(path: '/stock-picks', builder: (_, _) => const Scaffold(body: Text('Pick destination'))),
                GoRoute(path: '/stock-counts', builder: (_, _) => const Scaffold(body: Text('Count destination'))),
                GoRoute(path: '/products', builder: (_, state) =>
                    Scaffold(body: Text('Query: ${state.uri.queryParameters['barcode']}'))),
                GoRoute(
                  path: '/',
                  builder: (_, _) => const StockPickFormPage(companyId: 'BAS', branchId: 'BAS1', stockPickId: 'IP001'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await _hold(tester);
}

Future<void> _hold(WidgetTester tester, {Duration held = const Duration(milliseconds: 2050)}) async {
  final hold = await tester.startGesture(tester.getCenter(find.byIcon(Icons.graphic_eq_rounded)));
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pump(); // the hold starts counting here
  await tester.pump(held);
  await hold.up();
  await _settle(tester);
}

Future<void> _say(WidgetTester tester, _FakeSpeech speech, String text) async {
  speech.hear!([text], true);
  await _settle(tester);
  await _settle(tester);
  if (find.text('Proceed').evaluate().isNotEmpty) {
    await tester.tap(find.text('Proceed'));
    await _settle(tester);
  }
}

/// Closes the app and lets the open timers run out.
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 20));
}

Map<String, double> _lines(WidgetTester tester) => {
  for (final card in tester.widgetList<StockPickLineCard>(find.byType(StockPickLineCard, skipOffstage: false)))
    card.line.productTitle: card.line.qty,
};

void main() {
  testWidgets('keeps listening after the microphone permission prompt', (tester) async {
    final speech = _FakeSpeech(during: AppLifecycleState.inactive);
    await _startVoice(tester, speech);
    expect(find.text('Finish speaking'), findsOneWidget);

    await _say(tester, speech, 'change basmati rice quantity to ten');
    expect(_lines(tester), {'Basmati Rice': 10.0});
    await _close(tester);
  });

  testWidgets('still ends when the user leaves the app', (tester) async {
    await _startVoice(tester, _FakeSpeech(during: AppLifecycleState.hidden));
    expect(find.text('Finish speaking'), findsNothing);
    await _close(tester);
  });

  testWidgets('undo puts back a removed item, not an older quantity', (tester) async {
    final speech = _FakeSpeech();
    await _startVoice(tester, speech);
    await _say(tester, speech, 'add five cooking oil');
    await _hold(tester);
    await _say(tester, speech, 'change basmati rice quantity to ten');
    await _hold(tester);
    await _say(tester, speech, 'remove cooking oil');
    await tester.tap(find.text('Confirm'));
    await _settle(tester);
    expect(_lines(tester), {'Basmati Rice': 10.0});
    expect(find.text('Undo'), findsOneWidget);

    await _hold(tester);
    await _say(tester, speech, 'undo');
    expect(_lines(tester), {'Cooking Oil': 5.0, 'Basmati Rice': 10.0});
    await _close(tester);
  });

  testWidgets('undo takes back an added item, not an older quantity', (tester) async {
    final speech = _FakeSpeech();
    await _startVoice(tester, speech);
    await _say(tester, speech, 'change basmati rice quantity to ten');
    await _hold(tester);
    await _say(tester, speech, 'add five cooking oil');
    await _hold(tester);
    await _say(tester, speech, 'undo');
    expect(_lines(tester), {'Basmati Rice': 10.0});
    await _close(tester);
  });

  for (final (phrase, destination) in [
    ('Open Stock Picks', 'Pick destination'),
    ('Open Stock Count', 'Count destination'),
    ('Open Stock Counts', 'Count destination'),
    ('00 123 456', 'Query: 00123456'),
    ('Garden & Home', 'Query: garden & home'),
    ('Open product harry potter', 'Query: harry potter'),
  ]) {
    testWidgets('routes a clear final result without review: $phrase', (tester) async {
      final speech = _FakeSpeech();
      await _startVoice(tester, speech);
      speech.hear!([phrase], true);
      // A short wait in case a number or a name goes on after a pause.
      await tester.pump(const Duration(seconds: 2));
      await _settle(tester);
      expect(find.text(destination), findsOneWidget);
      expect(find.text('Proceed'), findsNothing);
      await _close(tester);
    });
  }

  testWidgets('silence retries without searching', (tester) async {
    final speech = _FakeSpeech();
    await _startVoice(tester, speech);
    await tester.pump(const Duration(seconds: 31));
    await tester.pump(const Duration(seconds: 3));
    await _settle(tester);
    expect(find.text('Finish speaking'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('letting go before two seconds does not start voice', (tester) async {
    await _startVoice(tester, _FakeSpeech());
    await tester.tap(find.byIcon(Icons.close));
    await _settle(tester);
    expect(find.text('Finish speaking'), findsNothing);
    await _hold(tester, held: const Duration(milliseconds: 1900));
    expect(find.text('Finish speaking'), findsNothing);
    await _close(tester);
  });
}
