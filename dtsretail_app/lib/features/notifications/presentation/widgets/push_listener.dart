import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/router.dart';
import '../../../../core/services/push_messaging.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/app_notification.dart';
import '../providers/notification_providers.dart';
import '../providers/push_registration.dart';

/// Sits above every page. Registers the phone when a user signs in, opens what
/// a tapped notification is about and keeps the inbox fresh.
class PushListener extends ConsumerStatefulWidget {
  const PushListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PushListener> createState() => _PushListenerState();
}

class _PushListenerState extends ConsumerState<PushListener> {
  late final AppLifecycleListener _lifecycle;
  final _subscriptions = <StreamSubscription<void>>[];

  /// A tap that waits for the user to be signed in.
  Map<String, dynamic>? _waiting;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        refreshNotifications(ref);
        ref.read(pushRegistrationProvider).resume();
      },
    );
    ref.listenManual(authStateProvider, _onAuth, fireImmediately: true);
    _listen();
  }

  Future<void> _listen() async {
    final started = await ref.read(pushRegistrationProvider).start();
    if (!started || !mounted) return;
    final push = ref.read(pushMessagingProvider);
    _subscriptions
      ..add(push.taps.listen(_onTap))
      ..add(push.arrivals.listen((_) => refreshNotifications(ref)));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }

  void _onAuth(AuthState? previous, AuthState next) {
    if (next is! AuthAuthenticated) return;
    if (previous is! AuthAuthenticated || previous.session.loginId != next.session.loginId) {
      ref.read(pushRegistrationProvider).register();
    }
    final data = _waiting;
    if (data == null) return;
    _waiting = null;
    // After the router has left the sign-in page, which would undo a push.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _open(data, replace: true);
    });
  }

  void _onTap(Map<String, dynamic> data) {
    if (ref.read(authStateProvider) is AuthAuthenticated) {
      _open(data);
    } else {
      _waiting = data;
    }
  }

  void _open(Map<String, dynamic> data, {bool replace = false}) {
    final isShift = data['type'] == shiftOpened || data['type'] == shiftClosed;
    final location = (isShift ? ShiftReference.fromEvent(data)?.location : null) ?? '/notifications';
    final router = ref.read(routerProvider);
    // A push keeps the page below, with whatever the user was entering there.
    replace ? router.go(location) : router.push(location);
    _markRead(int.tryParse('${data['notificationId']}'));
  }

  Future<void> _markRead(int? id) async {
    try {
      if (id != null) await ref.read(notificationRepositoryProvider).setRead(id, isRead: true);
    } catch (_) {
      // It stays unread in the inbox.
    }
    if (mounted) refreshNotifications(ref);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
