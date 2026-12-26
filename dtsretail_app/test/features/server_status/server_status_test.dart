import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:dtsretail_app/app/app.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/server_status/server_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Server implements HttpClientAdapter {
  /// Null means no answer.
  int? status = 200;
  Map<String, Object?> notice = {'maintenanceMode': false, 'forcedByServer': false};
  int checks = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    checks++;
    final status = this.status;
    if (status == null) throw DioException.connectionError(requestOptions: options, reason: 'offline');
    return ResponseBody.fromString(
      jsonEncode(notice),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}

class _SignedOut extends StateNotifier<AuthState> implements AuthStateNotifier {
  _SignedOut() : super(const AuthUnauthenticated());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Server server;
  late ServerStatusProbe probe;

  setUp(() {
    server = _Server();
    probe = ServerStatusProbe(Dio()..httpClientAdapter = server);
  });

  test('reads each kind of answer', () async {
    expect((await probe.check()).state, ServerState.online);

    server.notice = {'title': 'Upgrade', 'message': 'Back soon.', 'expectedBack': '10 PM', 'maintenanceMode': true};
    final maintenance = await probe.check();
    expect((maintenance.state, maintenance.title), (ServerState.maintenance, 'Upgrade'));
    expect(maintenance.message, 'Back soon. Expected back: 10 PM');

    // An older server without this address still runs.
    server.status = 404;
    expect((await probe.check()).state, ServerState.online);
    server.status = 503;
    expect((await probe.check()).state, ServerState.unavailable);
  });

  test("an outage shows the admin's own text once it has been read", () async {
    server.notice = {
      'maintenanceMode': false,
      'serverDown': {'title': 'Shop system down', 'message': 'Use the paper forms.'},
    };
    await probe.check();
    server.status = null;
    final down = await probe.check();
    expect((down.title, down.message), ('Shop system down', 'Use the paper forms.'));
  });

  testWidgets('alerts on an outage, keeps trying and says when it is over', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => _SignedOut()),
          serverStatusProbeProvider.overrideWithValue(probe),
        ],
        child: const DtsRetailApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('username_field')), 'SAM');

    // One lost check is not an outage.
    server.status = null;
    await tester.pump(const Duration(minutes: 1));
    await tester.pump();
    expect(find.text('Service unavailable'), findsNothing);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Service unavailable'), findsOneWidget);
    expect(find.text('SAM'), findsOneWidget, reason: 'the page below keeps what was typed');

    server.status = 200;
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text('Service unavailable'), findsNothing);
    expect(find.text('Back online'), findsOneWidget);
    expect(find.text('SAM'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Back online'), findsNothing);
  });

  testWidgets('the server is left alone while the app is in the background', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => _SignedOut()),
          serverStatusProbeProvider.overrideWithValue(probe),
        ],
        child: const DtsRetailApp(),
      ),
    );
    await tester.pumpAndSettle();
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    final before = server.checks;
    await tester.pump(const Duration(minutes: 10));
    expect(server.checks, before);

    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(server.checks, before + 1);
  });
}
