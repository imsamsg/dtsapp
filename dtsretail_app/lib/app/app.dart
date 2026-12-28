import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/storage/display_storage.dart';
import '../core/storage/theme_mode_storage.dart';
import '../features/notifications/presentation/widgets/push_listener.dart';
import '../features/server_status/server_status_banner.dart';
import '../shared/widgets/keyboard_dismisser.dart';
import 'router.dart';
import 'theme/app_theme.dart';
import 'theme/theme_mode.dart';

export 'theme/theme_mode.dart';

class DtsRetailApp extends ConsumerWidget {
  const DtsRetailApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    ref.listen(themeModeProvider, (_, mode) => ref.read(themeModeStorageProvider).asData?.value.save(mode));
    ref.listen(rowSizeProvider, (_, size) => ref.read(displayStorageProvider).asData?.value.saveRowSize(size));
    ref.listen(productViewProvider, (_, view) => ref.read(displayStorageProvider).asData?.value.saveProductView(view));
    ref.listen(
      sideMenuFoldedProvider,
      (_, folded) => ref.read(displayStorageProvider).asData?.value.saveMenuFolded(folded),
    );
    final rowSize = ref.watch(rowSizeProvider);
    return MaterialApp.router(
      title: 'DTS Retail',
      theme: appThemeLight.withRows(rowSize),
      darkTheme: appThemeDark.withRows(rowSize),
      themeMode: themeMode,
      scrollBehavior: const KeyboardHidingScrollBehavior(),
      // Status bar icons follow the theme; no screen sets them itself.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: (Theme.of(context).brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent),
        child: PushListener(
          child: ServerStatusBanner(child: KeyboardDismisser(child: child!)),
        ),
      ),
      routerConfig: router,
    );
  }
}
