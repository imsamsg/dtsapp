import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../app/theme/app_theme.dart';

/// True once the loading screen has been up long enough not to flash.
final startupShownProvider = StateProvider<bool>((ref) {
  final timer = Timer(StartupPage.minimum, () => ref.controller.state = true);
  ref.onDispose(timer.cancel);
  return false;
});

/// The app's version, or null where it cannot be read.
final appVersionProvider = FutureProvider<String?>((ref) async {
  try {
    return (await PackageInfo.fromPlatform()).version;
  } catch (_) {
    return null;
  }
});

/// What shows while the app opens, until the sign-in page or the overview is
/// ready: the logo, a moving bar and what is happening.
class StartupPage extends ConsumerStatefulWidget {
  const StartupPage({super.key});

  static const path = '/startup';

  /// The shortest time the screen shows.
  static const minimum = Duration(milliseconds: 900);

  @override
  ConsumerState<StartupPage> createState() => _StartupPageState();
}

class _StartupPageState extends ConsumerState<StartupPage> {
  var _message = 'Starting up…';
  late final Timer _next = Timer(
    const Duration(milliseconds: 400),
    () => setState(() => _message = 'Checking your sign-in…'),
  );

  @override
  void initState() {
    super.initState();
    _next;
  }

  @override
  void dispose() {
    _next.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final large = MediaQuery.sizeOf(context).shortestSide >= 600;
    final logo = large ? 104.0 : 88.0;
    final version = ref.watch(appVersionProvider).asData?.value;
    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(logo * .22),
                        boxShadow: const [BoxShadow(color: Color(0x474A1BEA), blurRadius: 28, offset: Offset(0, 10))],
                      ),
                      child: Image.asset('assets/images/bnext_logo.png', width: logo, height: logo),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'DTS Retail',
                      style: TextStyle(color: t.text, fontSize: large ? 26 : 23, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 26),
                    SizedBox(
                      width: 140,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          minHeight: 4,
                          color: t.primary,
                          backgroundColor: t.border,
                          semanticsLabel: 'Loading',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _message,
                      key: const Key('startup_message'),
                      style: TextStyle(color: t.muted, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Text(
                version == null ? '' : 'Version $version',
                style: TextStyle(color: t.muted, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
