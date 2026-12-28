import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../../pos_shift/presentation/shift_format.dart';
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

  /// Changes when a refused delete puts rows back, so they are built afresh
  /// instead of as already swiped away.
  int _restored = 0;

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
    final hasItems = inbox.valueOrNull?.isNotEmpty ?? false;
    return AppPageScaffold(
      currentPath: '/notifications',
      title: 'Notifications',
      showBack: Navigator.of(context).canPop(),
      subtitle: unread == 0 ? 'All read' : '$unread unread',
      trailing: [
        if (unread > 0)
          AppHeaderAction(
            key: const Key('read_all_button'),
            icon: Icons.done_all_rounded,
            label: 'Read all',
            onPressed: () => _run(_inbox.markAllRead()),
          ),
        if (hasItems)
          AppHeaderAction(
            key: const Key('clear_all_button'),
            icon: Icons.delete_sweep_outlined,
            label: 'Clear all',
            onPressed: _clearAll,
          ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: SegmentedTabs(
              labels: ['All', unread == 0 ? 'Unread' : 'Unread $unread'],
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
              data: (items) => RefreshIndicator(onRefresh: _refresh, child: items.isEmpty ? _empty() : _list(items)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(List<AppNotification> items) {
    final groups = _byDay(items);
    // Each row starts a group, ends one, or sits between.
    final rows = [
      for (final (heading, group) in groups)
        for (final (index, item) in group.indexed)
          (heading: index == 0 ? heading : null, item: item, last: index == group.length - 1),
    ];
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
      itemCount: rows.length + 1,
      itemBuilder: (context, index) {
        if (index == rows.length) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
            child: Text(
              'Tap to open the shift. Swipe left to delete.',
              style: TextStyle(color: context.tokens.muted, fontSize: 12),
            ),
          );
        }
        final (:heading, :item, :last) = rows[index];
        return Column(
          key: ValueKey('notification_row_${item.id}'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (heading != null)
              Padding(padding: const EdgeInsets.fromLTRB(2, 14, 2, 8), child: SectionHeading(heading)),
            Dismissible(
              key: ValueKey('notification_${item.id}_$_restored'),
              direction: DismissDirection.endToStart,
              background: const _DeleteBackground(),
              onDismissed: (_) => _delete(item),
              child: NotificationCard(
                item: item,
                place: (first: heading != null, last: last, wide: false),
                onTap: () => _open(item),
                onToggleRead: () => _run(_inbox.setRead(item.id, isRead: !item.isRead)),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Today, yesterday and earlier, in the order the server sent them.
  List<(String, List<AppNotification>)> _byDay(List<AppNotification> items) {
    final groups = {'Today': <AppNotification>[], 'Yesterday': <AppNotification>[], 'Earlier': <AppNotification>[]};
    for (final item in items) {
      final time = item.happenedAt;
      final day = time == null ? null : formatDayHeading(time);
      groups[groups.containsKey(day) ? day : 'Earlier']!.add(item);
    }
    return [
      for (final MapEntry(:key, :value) in groups.entries)
        if (value.isNotEmpty) (key, value),
    ];
  }

  Future<void> _clearAll() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all notifications?'),
        content: const Text('They are removed from this list for good.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            key: const Key('confirm_clear_all'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear all'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    // Clears both tabs, whichever is shown.
    await _run(ref.read(inboxProvider(false).notifier).clearAll());
  }

  Future<void> _delete(AppNotification item) async {
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    try {
      await _inbox.delete(item.id);
      messenger.showSnackBar(const SnackBar(content: Text('Notification deleted'), duration: Duration(seconds: 2)));
    } catch (error) {
      if (!mounted) return;
      setState(() => _restored++);
      messenger.showSnackBar(SnackBar(content: Text('$error')));
    }
  }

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

/// Shown behind a row while it is swiped away.
class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground();

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, AppTone.danger);
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 20),
      decoration: BoxDecoration(color: bg),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Delete',
            style: TextStyle(color: fg, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 8),
          Icon(Icons.delete_outline_rounded, color: fg),
        ],
      ),
    );
  }
}
