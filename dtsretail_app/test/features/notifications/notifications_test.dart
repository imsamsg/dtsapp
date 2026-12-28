import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:dtsretail_app/app/app.dart';
import 'package:dtsretail_app/core/api/api_exception.dart';
import 'package:dtsretail_app/core/api/dio_client.dart';
import 'package:dtsretail_app/core/services/push_messaging.dart';
import 'package:dtsretail_app/core/storage/secure_token_storage.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/notifications/data/notification_repository.dart';
import 'package:dtsretail_app/features/notifications/domain/app_notification.dart';
import 'package:dtsretail_app/features/notifications/presentation/pages/notifications_page.dart';
import 'package:dtsretail_app/features/notifications/presentation/providers/notification_providers.dart';
import 'package:dtsretail_app/features/notifications/presentation/providers/push_registration.dart';
import 'package:dtsretail_app/features/pos_shift/domain/entities/pos_shift.dart';
import 'package:dtsretail_app/features/pos_shift/domain/entities/shift_bill.dart';
import 'package:dtsretail_app/features/pos_shift/domain/repository/pos_shift_repository.dart';
import 'package:dtsretail_app/features/pos_shift/presentation/pages/pos_shift_detail_page.dart';
import 'package:dtsretail_app/features/pos_shift/presentation/providers/pos_shift_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

final _session = AuthSession(
  loginId: 'SAM',
  firstName: 'Sam',
  lastName: 'Tan',
  fullName: 'Sam Tan',
  companyId: 'BAS',
  branchId: 'B1',
  roleName: 'STAFF',
  features: const [],
  accessToken: 'a',
  refreshToken: 'r',
  accessTokenExpiresAt: DateTime(2100),
);

const _shiftData = {
  'companyId': 'BAS',
  'branchId': 'B1',
  'branchName': 'Bras Basah',
  'terminalId': 'T01',
  'operatorName': 'Ali Tan',
  'shiftNo': '14',
  'openedAt': '2026-12-26T10:00:00+08:00',
  'closedAt': '2026-12-26T21:02:00+08:00',
  'currency': 'SGD',
};

class _Repository implements NotificationRepository {
  final items = [
    const AppNotification(
      id: 1,
      type: shiftClosed,
      title: 'Shift closed · Front Counter',
      message: 'Sentence from the server',
      isRead: false,
      createdAt: null,
      data: {..._shiftData, 'totalSales': 4812.6, 'variance': -12.4},
    ),
    const AppNotification(
      id: 2,
      type: 'STOCK_LOW',
      title: 'Low stock',
      message: 'Fineliner Pen has 2 left.',
      isRead: true,
      createdAt: null,
    ),
  ];
  final devices = <String>[];
  final removed = <String>[];
  bool fails = false;

  @override
  Future<List<AppNotification>> list({required bool unreadOnly}) async =>
      items.where((item) => !unreadOnly || !item.isRead).toList();

  @override
  Future<int> unreadCount() async => items.where((item) => !item.isRead).length;

  @override
  Future<void> setRead(int id, {required bool isRead}) async {
    if (fails) throw const NetworkException('Unable to reach the server.');
    final index = items.indexWhere((item) => item.id == id);
    items[index] = items[index].withRead(isRead);
  }

  @override
  Future<void> delete(int id) async {
    if (fails) throw const NetworkException('Unable to reach the server.');
    items.removeWhere((item) => item.id == id);
  }

  @override
  Future<void> deleteAll() async {
    if (fails) throw const NetworkException('Unable to reach the server.');
    items.clear();
  }

  @override
  Future<void> markAllRead() async {
    for (final (index, item) in items.indexed) {
      items[index] = item.withRead(true);
    }
  }

  @override
  Future<void> registerDevice({
    required String token,
    required String platform,
    String? deviceName,
    String? appVersion,
  }) async {
    if (fails) throw const NetworkException('Unable to reach the server.');
    devices.add('$platform $token');
  }

  @override
  Future<void> unregisterDevice(String token) async => removed.add(token);
}

class _Push implements PushMessaging {
  _Push({this.isSetUp = true, this.isAllowed = true});

  final bool isSetUp;
  bool isAllowed;
  int asked = 0;
  int deleted = 0;
  final tapped = StreamController<Map<String, dynamic>>();
  final refreshed = StreamController<String>.broadcast();

  @override
  Future<bool> start() async => isSetUp;
  @override
  Future<bool> askPermission() async {
    asked++;
    return isAllowed;
  }

  @override
  Future<bool> hasPermission() async => isAllowed;
  @override
  Future<String?> token() async => 'token-1';
  @override
  Stream<String> get tokens => refreshed.stream;
  @override
  Future<void> deleteToken() async => deleted++;
  @override
  Stream<void> get arrivals => const Stream.empty();
  @override
  Stream<Map<String, dynamic>> get taps => tapped.stream;
}

class _Shifts implements PosShiftRepository {
  @override
  Future<List<ShiftBill>> getBills({
    required String companyId,
    required String branchId,
    required String terminalId,
    required String shiftNo,
  }) async => const [];

  @override
  Future<List<PosShift>> search({
    required String companyId,
    required String branchId,
    String? terminalId,
    DateTime? fromDate,
    DateTime? toDate,
  }) async => [
    for (final no in ['13', '14']) _shift(no),
  ];
}

PosShift _shift(String shiftNo) => PosShift(
  companyId: 'BAS',
  branchId: 'B1',
  terminalId: 'T01',
  termName: 'Front Counter',
  shiftNo: shiftNo,
  shiftDateStr: '2026-12-26',
  logOnDateTimeStr: '2026-12-26T10:00:00',
  logOffDateTimeStr: '2026-12-26T21:02:00',
  posOperatorId: 'ALI',
  amountCash: 0,
  amountNonCash: 0,
  amountVariance: 0,
  openAmount: 0,
  cashInDraw: 0,
  cashCollected: 0,
  amountDrawn: 0,
  targetAmount: 0,
  totalGstAmount: 0,
  totalBills: 0,
  totalQty: 0,
  totalCost: 0,
  lineDelYN: false,
  totalLineDel: 0,
  voidSaleYN: false,
  totalVoidSale: 0,
  paymentSummary: const [],
);

class _Auth extends StateNotifier<AuthState> implements AuthStateNotifier {
  _Auth(super.state);

  void become(AuthState next) => state = next;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Repository repository;
  late _Push push;
  late _Auth auth;

  setUp(() {
    repository = _Repository();
    push = _Push();
    auth = _Auth(AuthAuthenticated(_session));
  });

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(414, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => auth),
          notificationRepositoryProvider.overrideWithValue(repository),
          pushMessagingProvider.overrideWithValue(push),
          pushRegistrationProvider.overrideWithValue(PushRegistration(push, repository)),
          posShiftRepositoryProvider.overrideWithValue(_Shifts()),
        ],
        child: const DtsRetailApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openInbox(WidgetTester tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('notifications_button')));
    await tester.pumpAndSettle();
  }

  group('inbox', () {
    testWidgets('shows the unread count, the figures and plain messages', (tester) async {
      await pumpApp(tester);
      expect(
        find.descendant(of: find.byKey(const Key('notifications_button')), matching: find.text('1')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('notifications_button')));
      await tester.pumpAndSettle();
      expect(find.text('Ali Tan · Bras Basah · #14'), findsOneWidget);
      expect(find.text('Sales SGD 4,812.60'), findsOneWidget);
      expect(find.text('Short SGD 12.40'), findsOneWidget);
      expect(find.text('Fineliner Pen has 2 left.'), findsOneWidget);
      expect(find.text('Unread 1'), findsOneWidget);
    });

    testWidgets('a tap opens that shift and marks the row read', (tester) async {
      await openInbox(tester);
      await tester.tap(find.text('Shift closed · Front Counter'));
      await tester.pumpAndSettle();
      expect(find.byType(PosShiftDetailPage), findsOneWidget);
      expect(find.text('Shift #14'), findsOneWidget);
      expect(repository.items.first.isRead, isTrue);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(NotificationsPage), findsOneWidget);
      expect(find.text('Unread'), findsOneWidget);
    });

    testWidgets('read and unread can be switched, one or all', (tester) async {
      await openInbox(tester);
      await tester.tap(find.byTooltip('Mark as unread'));
      await tester.pumpAndSettle();
      expect(find.text('Unread 2'), findsOneWidget);

      await tester.tap(find.byKey(const Key('read_all_button')));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Mark as unread'), findsNWidgets(2));
      expect(find.byKey(const Key('read_all_button')), findsNothing);

      await tester.tap(find.text('Unread'));
      await tester.pumpAndSettle();
      expect(find.text('All caught up'), findsOneWidget);
    });

    testWidgets('a swipe to the left deletes it', (tester) async {
      await openInbox(tester);
      await tester.drag(find.text('Fineliner Pen has 2 left.'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text('Fineliner Pen has 2 left.'), findsNothing);
      expect(find.text('Notification deleted'), findsOneWidget);
      expect(repository.items.map((item) => item.id), [1]);
    });

    testWidgets('clear all asks first, then empties the list', (tester) async {
      await openInbox(tester);
      await tester.tap(find.byKey(const Key('clear_all_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repository.items, hasLength(2));

      await tester.tap(find.byKey(const Key('clear_all_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_clear_all')));
      await tester.pumpAndSettle();
      expect(repository.items, isEmpty);
      expect(find.text('No notifications yet'), findsOneWidget);
      expect(find.byKey(const Key('clear_all_button')), findsNothing);
    });

    testWidgets('a refused delete brings the row back', (tester) async {
      await openInbox(tester);
      repository.fails = true;
      await tester.drag(find.text('Fineliner Pen has 2 left.'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text('Fineliner Pen has 2 left.'), findsOneWidget);
      expect(find.text('Unable to reach the server.'), findsOneWidget);
    });

    testWidgets('a refused change is taken back and explained', (tester) async {
      await openInbox(tester);
      repository.fails = true;
      await tester.tap(find.byTooltip('Mark as read'));
      await tester.pumpAndSettle();
      expect(find.text('Unable to reach the server.'), findsOneWidget);
      expect(find.byTooltip('Mark as read'), findsOneWidget);
    });
  });

  group('phone push', () {
    testWidgets('a tapped push opens its shift on top of the current page', (tester) async {
      await pumpApp(tester);
      push.tapped.add({..._shiftData, 'type': shiftClosed, 'notificationId': '1'});
      await tester.pumpAndSettle();
      expect(find.text('Shift #14'), findsOneWidget);
      expect(repository.items.first.isRead, isTrue);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('New count'), findsOneWidget);
    });

    testWidgets('a push tapped while signed out opens after sign-in', (tester) async {
      auth = _Auth(const AuthUnauthenticated());
      await pumpApp(tester);
      push.tapped.add({..._shiftData, 'type': shiftClosed, 'notificationId': '1'});
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
      expect(push.asked, 0);

      auth.become(AuthAuthenticated(_session));
      await tester.pumpAndSettle();
      expect(find.text('Shift #14'), findsOneWidget);
    });

    testWidgets('a test push opens the inbox', (tester) async {
      await pumpApp(tester);
      push.tapped.add({'type': 'NOTIFICATION_TEST', 'notificationId': '2'});
      await tester.pumpAndSettle();
      expect(find.byType(NotificationsPage), findsOneWidget);
    });

    test('the phone is registered, follows a new token and is removed', () async {
      final registration = PushRegistration(push, repository);
      await registration.register();
      push.refreshed.add('token-2');
      await pumpEventQueue();
      expect(repository.devices, ['ANDROID token-1', 'ANDROID token-2']);

      await registration.unregister();
      expect(repository.removed, ['token-2']);
      expect(push.deleted, 1);

      // Deleting a token can make Firebase issue another one.
      push.refreshed.add('token-3');
      await pumpEventQueue();
      expect(repository.devices, hasLength(2));
    });

    test('coming back retries without asking for permission again', () async {
      push.isAllowed = false;
      final registration = PushRegistration(push, repository);
      await registration.register();
      expect(repository.devices, isEmpty);

      push.isAllowed = true;
      repository.fails = true;
      await registration.resume();
      repository.fails = false;
      await registration.resume();
      await registration.resume();
      expect(repository.devices, ['ANDROID token-1']);
      expect(push.asked, 1);
    });

    test('nothing is asked or sent when Firebase is not set up', () async {
      push = _Push(isSetUp: false);
      final registration = PushRegistration(push, repository);
      await registration.register();
      await registration.resume();
      await registration.unregister();
      expect((push.asked, push.deleted, repository.devices.length), (0, 0, 0));
    });

    test('signing out removes the phone before the session ends', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlutterSecureStorage.setMockInitialValues({});
      final server = _Server();
      final container = ProviderContainer(overrides: [pushMessagingProvider.overrideWithValue(push)]);
      addTearDown(container.dispose);
      container.read(dioClientProvider).httpClientAdapter = server;
      await container.read(secureTokenStorageProvider).saveSession(_session);

      await container.read(authStateProvider.notifier).logout();
      expect(server.calls, ['/notifications/devices/unregister Bearer a', '/auth/revoke Bearer a']);
      expect(push.deleted, 1);
      expect(container.read(authStateProvider), isA<AuthUnauthenticated>());
    });
  });
}

class _Server implements HttpClientAdapter {
  final calls = <String>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    calls.add('${options.path} ${options.headers['Authorization']}');
    return ResponseBody.fromString(
      '{}',
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}
