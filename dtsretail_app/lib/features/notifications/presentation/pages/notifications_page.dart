import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../domain/app_notification.dart';
import '../providers/notification_providers.dart';
import '../widgets/notification_card.dart';

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  bool _unreadOnly = false;

  InboxNotifier get _inbox => ref.read(inboxProvider(_unreadOnly).notifier);

  Future<void> _run(Future<void> change) async {
    try {
      await change;
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  void _open(AppNotification item) {
    if (!item.isRead) _run(_inbox.setRead(item.id, isRead: true));
    if (item.shift case final shift?) context.push(shift.location);
  }

  Future<void> _refresh() async {
    refreshNotifications(ref);
    try {
      await ref.read(inboxProvider(_unreadOnly).future);
    } catch (_) {
      // The page shows the provider's error.
    }
  }

  @override
  Widget build(BuildContext context) {
    final inbox = ref.watch(inboxProvider(_unreadOnly));
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    return AppPageScaffold(
      currentPath: '/notifications',
      eyebrow: 'Your alerts',
      title: 'Notifications',
      showBack: Navigator.of(context).canPop(),
      // The inbox belongs to the user, not to a warehouse.
      showWarehouse: false,
      trailing: [
        if (unread > 0)
          AppHeaderAction(
            key: const Key('read_all_button'),
            icon: Icons.done_all_rounded,
            label: 'Read all',
            onPressed: () => _run(_inbox.markAllRead()),
          ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SegmentedTabs(
              labels: ['All', unread == 0 ? 'Unread' : 'Unread ($unread)'],
              selected: _unreadOnly ? 1 : 0,
              onChanged: (tab) => setState(() => _unreadOnly = tab == 1),
            ),
          ),
          Expanded(
            child: inbox.when(
              skipLoadingOnReload: true,
              // A failed refresh keeps the list that is already shown.
              skipError: true,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => AppErrorView(message: '$error', onRetry: () => refreshNotifications(ref)),
              data: (items) => RefreshIndicator(
                onRefresh: _refresh,
                child: items.isEmpty ? _empty() : _list(items),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(List<AppNotification> items) => CardListView(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
    gap: 10,
    itemCount: items.length,
    itemBuilder: (_, index) {
      final item = items[index];
      return NotificationCard(
        key: ValueKey(item.id),
        item: item,
        onTap: () => _open(item),
        onToggleRead: () => _run(_inbox.setRead(item.id, isRead: !item.isRead)),
      );
    },
  );

  /// Scrolls, so it can still be pulled down to refresh.
  Widget _empty() => LayoutBuilder(
    builder: (_, constraints) => SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: SizedBox(
        height: constraints.maxHeight,
        child: EmptyResultsView(
          icon: Icons.notifications_none_rounded,
          title: _unreadOnly ? 'All caught up' : 'No notifications yet',
          message: _unreadOnly
              ? 'You have read everything.'
              : 'Shift alerts appear here once an admin adds you under Settings › Notifications in the back office.',
        ),
      ),
    ),
  );
}
