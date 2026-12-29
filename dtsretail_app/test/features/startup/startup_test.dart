import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dtsretail_app/app/app.dart';
import 'package:dtsretail_app/core/storage/secure_token_storage.dart';
import 'package:dtsretail_app/features/startup/startup_page.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'guided_tour_done_v1': true}));

  testWidgets('the loading screen shows the logo and what is happening, then the sign-in page', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: DtsRetailApp()));
    await tester.pump();

    expect(find.byType(StartupPage), findsOneWidget);
    expect(find.text('DTS Retail'), findsOneWidget);
    expect(find.text('Starting up…'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Checking your sign-in…'), findsOneWidget);
    expect(find.byType(StartupPage), findsOneWidget, reason: 'stays a moment so it does not flash');

    await tester.pump(StartupPage.minimum);
    await tester.pumpAndSettle();
    expect(find.byType(StartupPage), findsNothing);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('a saved sign-in that cannot be read opens the sign-in page instead of hanging', (tester) async {
    FlutterSecureStorage.setMockInitialValues({'auth_session_json': 'left by a backup'});
    await tester.pumpWidget(const ProviderScope(child: DtsRetailApp()));
    await tester.pump(StartupPage.minimum);
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
  });

  test('an unreadable saved sign-in is forgotten', () async {
    FlutterSecureStorage.setMockInitialValues({'auth_session_json': '{"loginId": 1}'});
    final storage = SecureTokenStorage(const FlutterSecureStorage());

    expect(await storage.readSession(), isNull);
    expect(await const FlutterSecureStorage().read(key: 'auth_session_json'), isNull);
  });
}
