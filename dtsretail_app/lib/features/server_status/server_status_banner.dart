import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_theme.dart';
import '../../shared/widgets/app_components.dart';
import 'server_status.dart';

/// Sits above every page. Checks the server while the app is open, shows an
/// alert across the top during an outage and says when it is over.
class ServerStatusBanner extends ConsumerStatefulWidget {
  const ServerStatusBanner({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ServerStatusBanner> createState() => _ServerStatusBannerState();
}

class _ServerStatusBannerState extends ConsumerState<ServerStatusBanner> {
  static const _backOnlineFor = Duration(seconds: 4);

  late final ServerStatusNotifier _status;
  late final AppLifecycleListener _lifecycle;
  Timer? _hide;
  bool _isBack = false;

  @override
  void initState() {
    super.initState();
    _status = ref.read(serverStatusProvider.notifier);
    _lifecycle = AppLifecycleListener(onResume: _status.start, onPause: _status.stop);
    // After the first frame, as a provider must not change during a build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _status.start();
    });
    ref.listenManual(serverStatusProvider.select((status) => status.state), (previous, next) {
      _hide?.cancel();
      final isBack = next == ServerState.online && (previous?.isDown ?? false);
      if (isBack) {
        _hide = Timer(_backOnlineFor, () {
          if (mounted) setState(() => _isBack = false);
        });
      }
      if (_isBack != isBack) setState(() => _isBack = isBack);
    });
  }

  @override
  void dispose() {
    _hide?.cancel();
    _lifecycle.dispose();
    if (_status.mounted) _status.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(serverStatusProvider);
    final isShown = status.state.isDown || _isBack;
    return Column(
      children: [
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
          alignment: Alignment.topCenter,
          child: isShown
              ? _Bar(status: status, onRetry: _status.check)
              : const SizedBox(width: double.infinity),
        ),
        Expanded(
          // The bar already keeps clear of the phone's status bar. This stays in
          // the tree so that the page below keeps its state.
          child: MediaQuery.removePadding(context: context, removeTop: isShown, child: widget.child),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.status, required this.onRetry});

  final ServerStatus status;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final isDown = status.state.isDown;
    final (bg, fg) = toneColors(context, serverTone(status.state));
    return Semantics(
      liveRegion: true,
      child: Material(
        color: bg,
        shape: Border(bottom: BorderSide(color: fg.withValues(alpha: .35))),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              children: [
                Icon(serverIcon(status.state), size: 22, color: fg),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isDown ? status.title : 'Back online',
                        style: TextStyle(color: fg, fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        isDown ? status.message : 'The server is working again.',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: fg, fontSize: 12.5, height: 1.35),
                      ),
                    ],
                  ),
                ),
                if (isDown)
                  TextButton(
                    onPressed: onRetry,
                    style: TextButton.styleFrom(foregroundColor: fg),
                    child: const Text('Try now'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

AppTone serverTone(ServerState state) => switch (state) {
  ServerState.checking => AppTone.neutral,
  ServerState.online => AppTone.success,
  ServerState.maintenance => AppTone.warning,
  ServerState.unavailable => AppTone.danger,
};

IconData serverIcon(ServerState state) => switch (state) {
  ServerState.checking => Icons.cloud_outlined,
  ServerState.online => Icons.cloud_done_outlined,
  ServerState.maintenance => Icons.build_outlined,
  ServerState.unavailable => Icons.cloud_off_rounded,
};

/// A coloured dot and one word, such as "Online".
class ServerStatusIndicator extends ConsumerWidget {
  const ServerStatusIndicator({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(serverStatusProvider.select((status) => status.state));
    final (_, color) = toneColors(context, serverTone(state));
    return Semantics(
      label: 'Server ${state.label}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          // Only the dot is left when the header is tight.
          Flexible(
            child: Text(
              state.label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.fade,
              style: TextStyle(color: context.tokens.muted, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
