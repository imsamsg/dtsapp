import 'package:dtsretail_app/app/app.dart';
import 'package:dtsretail_app/app/router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('dark mode is remembered the next time the app opens', (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    Future<ProviderContainer> open() async {
      final container = ProviderContainer(
        overrides: [
          routerProvider.overrideWithValue(
            GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('home')))]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(key: UniqueKey(), container: container, child: const DtsRetailApp()),
      );
      await tester.pumpAndSettle();
      return container;
    }

    Brightness shown() => Theme.of(tester.element(find.text('home'))).brightness;

    final first = await open();
    expect(shown(), Brightness.light);
    first.read(themeModeProvider.notifier).state = ThemeMode.dark;
    await tester.pumpAndSettle();
    expect(shown(), Brightness.dark);

    await open();
    expect(shown(), Brightness.dark);
  });
}
