import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/dio_client.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/notification_repository.dart';
import '../../domain/app_notification.dart';

final notificationRepositoryProvider = Provider((ref) => NotificationRepository(ref.watch(dioClientProvider)));

/// Null while nobody is signed in.
final _userProvider = Provider<String?>(
  (ref) => ref.watch(authStateProvider.select((auth) => auth is AuthAuthenticated ? auth.session.loginId : null)),
);

/// For the badges. They stay hidden when this fails.
final unreadCountProvider = FutureProvider<int>((ref) async {
  if (ref.watch(_userProvider) == null) return 0;
  return ref.watch(notificationRepositoryProvider).unreadCount();
});

/// The inbox. The argument is true for unread notifications only.
final inboxProvider = AsyncNotifierProvider.autoDispose.family<InboxNotifier, List<AppNotification>, bool>(
  InboxNotifier.new,
);

class InboxNotifier extends AutoDisposeFamilyAsyncNotifier<List<AppNotification>, bool> {
  @override
  Future<List<AppNotification>> build(bool arg) async {
    if (ref.watch(_userProvider) == null) return const [];
    return ref.watch(notificationRepositoryProvider).list(unreadOnly: arg);
  }

  /// Shows the change at once and takes it back if the server refuses. In the
  /// unread list the row stays, so it can be marked unread again.
  Future<void> setRead(int id, {required bool isRead}) => _change(
    (item) => item.id == id ? item.withRead(isRead) : item,
    () => ref.read(notificationRepositoryProvider).setRead(id, isRead: isRead),
  );

  /// Takes it off the list at once and puts it back if the server refuses.
  Future<void> delete(int id) async {
    final link = ref.keepAlive();
    final before = state;
    state = state.whenData((items) => items.where((item) => item.id != id).toList());
    try {
      await ref.read(notificationRepositoryProvider).delete(id);
      ref.invalidate(unreadCountProvider);
      ref.invalidate(inboxProvider(!arg));
    } catch (_) {
      state = before;
      rethrow;
    } finally {
      link.close();
    }
  }

  /// Empties the list at once and puts it back if the server refuses.
  Future<void> clearAll() async {
    final link = ref.keepAlive();
    final before = state;
    state = const AsyncData([]);
    try {
      await ref.read(notificationRepositoryProvider).deleteAll();
      ref.invalidate(unreadCountProvider);
      ref.invalidate(inboxProvider(!arg));
    } catch (_) {
      state = before;
      rethrow;
    } finally {
      link.close();
    }
  }

  Future<void> markAllRead() =>
      _change((item) => item.withRead(true), ref.read(notificationRepositoryProvider).markAllRead);

  Future<void> _change(AppNotification Function(AppNotification) edit, Future<void> Function() send) async {
    final link = ref.keepAlive();
    final before = state;
    state = state.whenData((items) => items.map(edit).toList());
    try {
      await send();
      ref.invalidate(unreadCountProvider);
      ref.invalidate(inboxProvider(!arg));
    } catch (_) {
      state = before;
      rethrow;
    } finally {
      link.close();
    }
  }
}

/// Reads the inbox again, such as when a push arrives.
void refreshNotifications(WidgetRef ref) {
  ref.invalidate(unreadCountProvider);
  ref.invalidate(inboxProvider);
}
