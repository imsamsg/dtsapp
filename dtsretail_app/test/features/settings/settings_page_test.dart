import 'package:dtsretail_app/app/theme/app_theme.dart';
import 'package:dtsretail_app/core/voice/voice_settings.dart';
import 'package:dtsretail_app/core/storage/display_storage.dart';
import 'package:dtsretail_app/app/theme/theme_mode.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/settings/presentation/pages/settings_page.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends StateNotifier<AuthState> implements AuthStateNotifier {
  _Auth()
    : super(AuthAuthenticated(AuthSession(
        loginId: 'SAM', firstName: 'Sam', lastName: 'Tan', fullName: 'Sam Tan', companyId: 'BAS', branchId: 'BAS1',
        roleName: 'STAFF', features: const [], accessToken: 'a', refreshToken: 'r',
        accessTokenExpiresAt: DateTime(2100),
      )));

  bool loggedOut = false;

  @override
  Future<void> logout() async => loggedOut = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('shows the user, changes the theme and logs out', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 1400);
    addTearDown(tester.view.reset);
    final auth = _Auth();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => auth),
          warehousesProvider.overrideWith((ref, companyId) async => const []),
          canSwitchCompanyProvider.overrideWithValue(false),
        ],
        child: const MaterialApp(home: SettingsPage()),
      ),
    );
    await tester.pump();
    final container = ProviderScope.containerOf(tester.element(find.byType(SettingsPage)));

    expect(find.text('Sam Tan'), findsOneWidget);
    expect(find.textContaining('BAS1'), findsOneWidget);
    expect(find.text('Switch company'), findsNothing);

    for (final (label, mode) in [('Dark', ThemeMode.dark), ('Auto', ThemeMode.system), ('Light', ThemeMode.light)]) {
      await tester.tap(find.text(label));
      await tester.pump();
      expect(container.read(themeModeProvider), mode);
    }

    expect(container.read(rowSizeProvider), RowSize.compact);
    await tester.tap(find.text('Comfortable'));
    await tester.pumpAndSettle();
    expect(container.read(rowSizeProvider), RowSize.comfortable);

    await tester.tap(find.byKey(const Key('logout_button')));
    expect(auth.loggedOut, isTrue);
  });

  Future<ProviderContainer> pumpSettings(WidgetTester tester, {required bool canSwitch}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => _Auth()),
          warehousesProvider.overrideWith((ref, companyId) async => const []),
          canSwitchCompanyProvider.overrideWithValue(canSwitch),
        ],
        child: const MaterialApp(home: SettingsPage()),
      ),
    );
    await tester.pump();
    return ProviderScope.containerOf(tester.element(find.byType(SettingsPage)));
  }

  testWidgets('turns voice on and off from Settings, and keeps it for next time', (tester) async {
    SharedPreferences.setMockInitialValues({'guided_tour_done_v1': true, 'bnext.voice.SAM.guide_v1': true});
    final container = await pumpSettings(tester, canSwitch: false);

    expect(find.text('BNext Voice'), findsOneWidget);
    expect(find.text('Accent'), findsNothing);
    expect(container.read(voiceSettingsProvider).enabled, isFalse);

    await tester.tap(find.byKey(const Key('voice_enabled_switch')));
    await tester.pumpAndSettle();
    expect(container.read(voiceSettingsProvider).enabled, isTrue);
    expect(find.text('Accent'), findsOneWidget);
    expect(find.text('Spoken replies'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('bnext.voice.SAM.enabled'), isTrue);

    await tester.tap(find.byKey(const Key('voice_enabled_row')));
    await tester.pumpAndSettle();
    expect(container.read(voiceSettingsProvider).enabled, isFalse);
    expect(prefs.getBool('bnext.voice.SAM.enabled'), isFalse);
    expect(find.text('Accent'), findsNothing);
  });

  testWidgets('offers Switch company only to users with more than one company', (tester) async {
    SharedPreferences.setMockInitialValues({'guided_tour_done_v1': true, 'bnext.voice.SAM.guide_v1': true});
    await pumpSettings(tester, canSwitch: true);
    expect(find.text('Switch company'), findsOneWidget);
  });

  testWidgets('the log out button in the top bar asks first', (tester) async {
    SharedPreferences.setMockInitialValues({'guided_tour_done_v1': true, 'bnext.voice.SAM.guide_v1': true});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 1600);
    addTearDown(tester.view.reset);
    final auth = _Auth();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => auth),
          warehousesProvider.overrideWith((ref, companyId) async => const []),
          canSwitchCompanyProvider.overrideWithValue(true),
        ],
        child: const MaterialApp(home: SettingsPage()),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('header_logout')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(auth.loggedOut, isFalse);

    await tester.tap(find.byKey(const Key('header_logout')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('header_logout_confirm')));
    await tester.pumpAndSettle();
    expect(auth.loggedOut, isTrue);
  });
}
