import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../guided_tour/tour_targets.dart';
import '../providers/notification_providers.dart';

/// Header button that opens the notifications and counts the unread ones.
AppHeaderAction alertsAction(BuildContext context, WidgetRef ref) => AppHeaderAction(
  key: const Key('notifications_button'),
  tourTarget: TourTargetId.alerts,
  icon: Icons.notifications_none_rounded,
  label: 'Alerts',
  badge: ref.watch(unreadCountProvider).valueOrNull ?? 0,
  onPressed: () => context.push('/notifications'),
);
