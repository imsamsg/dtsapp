import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/services/barcode_scanner_service.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../authentication/domain/entities/auth_session.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../pos_shift/presentation/providers/pos_shift_providers.dart';
import '../../../stock_count/presentation/providers/stock_count_providers.dart';
import '../../../stock_pick/presentation/providers/stock_pick_providers.dart';

typedef _Branch = ({String companyId, String branchId});

/// Number of shifts that logged on today for the branch.
final _todayShiftsProvider = FutureProvider.autoDispose
    .family<int, _Branch>((ref, branch) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final shifts = await ref.watch(searchPosShiftsUsecaseProvider)(
        companyId: branch.companyId,
        branchId: branch.branchId,
        fromDate: today,
        toDate: today,
      );
      return shifts.length;
    });

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    if (authState is! AuthAuthenticated) return const SizedBox.shrink();
    final session = authState.session;

    final countsOpen = ref.watch(
      stockCountSearchProvider(
        StockCountSearchQuery(
          companyId: session.companyId,
          branchId: session.branchId,
          status: 'OPEN',
        ),
      ),
    );
    final picksOpen = ref.watch(
      stockPickSearchProvider(
        StockPickSearchQuery(
          companyId: session.companyId,
          branchId: session.branchId,
          status: 'OPEN',
        ),
      ),
    );
    final shiftsToday = ref.watch(
      _todayShiftsProvider((
        companyId: session.companyId,
        branchId: session.branchId,
      )),
    );

    String number(AsyncValue<int> v) =>
        v.maybeWhen(data: (n) => '$n', orElse: () => '—');

    final activity = <_Activity>[
      for (final c in countsOpen.asData?.value.items ?? const [])
        _Activity(
          icon: Icons.fact_check_outlined,
          title: 'Count ${c.stockcntId} · ${c.status}',
          meta: '${c.whseCode} · ${c.dateUpdated}',
          stamp: c.dateUpdated,
        ),
      for (final p in picksOpen.asData?.value.items ?? const [])
        _Activity(
          icon: Icons.local_shipping_outlined,
          title: 'Pick ${p.stockPickId} · ${p.status}',
          meta: '${p.whseCode} · ${p.dateUpdated}',
          stamp: p.dateUpdated,
        ),
    ]..sort((a, b) => b.stamp.compareTo(a.stamp));

    return AppPageScaffold(
      currentPath: '/dashboard',
      eyebrow: 'DTS Retail / Operations',
      title: 'Overview',
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(authStateProvider.notifier).restoreSession();
          ref.invalidate(stockCountSearchProvider);
          ref.invalidate(stockPickSearchProvider);
          ref.invalidate(_todayShiftsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _Greeting(session: session),
            const SizedBox(height: 16),
            _KpiGrid(
              cards: [
                _KpiData(
                  'Open counts',
                  number(countsOpen.whenData((r) => r.totalElements)),
                  'in progress',
                  Icons.fact_check_outlined,
                ),
                _KpiData(
                  'Open picks',
                  number(picksOpen.whenData((r) => r.totalElements)),
                  'in progress',
                  Icons.local_shipping_outlined,
                ),
                _KpiData(
                  "Today's shifts",
                  number(shiftsToday),
                  'POS terminals',
                  Icons.desktop_windows_outlined,
                ),
                const _KpiData(
                  'Low-stock SKUs',
                  '—',
                  'not available yet',
                  Icons.inventory_2_outlined,
                ),
              ],
            ),
            const SizedBox(height: 20),
            const SectionHeading('Quick actions'),
            const SizedBox(height: 12),
            Row(
              children: [
                _QuickAction(
                  icon: Icons.fact_check_outlined,
                  label: 'New count',
                  onTap: () => context.go('/stock-counts'),
                ),
                const SizedBox(width: 10),
                _QuickAction(
                  icon: Icons.local_shipping_outlined,
                  label: 'New pick',
                  onTap: () => context.go('/stock-picks'),
                ),
                const SizedBox(width: 10),
                _QuickAction(
                  icon: Icons.qr_code_scanner_rounded,
                  label: 'Scan item',
                  onTap: () => _scanFromDashboard(context, ref),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _SessionCard(session: session),
            const SizedBox(height: 20),
            SectionHeading(
              'Recent activity',
              trailing: 'View all',
              onTrailingTap: () => context.go('/stock-counts'),
            ),
            const SizedBox(height: 12),
            _ActivityList(items: activity.take(3).toList()),
          ],
        ),
      ),
    );
  }

  Future<void> _scanFromDashboard(BuildContext context, WidgetRef ref) async {
    final barcode = await ref.read(barcodeScannerServiceProvider).scan(context);
    if (barcode != null && context.mounted) {
      context.push(
        Uri(
          path: '/products',
          queryParameters: {'barcode': barcode},
        ).toString(),
      );
    }
  }
}

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

class _Greeting extends StatelessWidget {
  const _Greeting({required this.session});
  final AuthSession session;

  String get _salutation {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Morning';
    if (hour < 17) return 'Afternoon';
    return 'Evening';
  }

  String get _initials {
    String first(String s) => s.isEmpty ? '' : s[0].toUpperCase();
    final value = first(session.firstName) + first(session.lastName);
    return value.isEmpty ? '?' : value;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final now = DateTime.now();
    final date =
        '${_weekdays[now.weekday - 1]}, ${now.day} ${_months[now.month - 1]} ${now.year}';
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$_salutation, ${session.firstName}',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(date, style: TextStyle(color: t.muted, fontSize: 13)),
            ],
          ),
        ),
        CircleAvatar(
          radius: 22,
          backgroundColor: t.tint,
          child: Text(
            _initials,
            style: TextStyle(
              color: t.primary,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ),
      ],
    );
  }
}

class _KpiData {
  const _KpiData(this.label, this.value, this.context, this.icon);
  final String label;
  final String value;
  final String context;
  final IconData icon;
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.cards});
  final List<_KpiData> cards;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var row = 0; row < cards.length; row += 2) ...[
          if (row > 0) const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _KpiCard(cards[row])),
              const SizedBox(width: 12),
              Expanded(
                child: row + 1 < cards.length
                    ? _KpiCard(cards[row + 1])
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard(this.data);
  final _KpiData data;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  data.label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
              ),
              Icon(data.icon, size: 18, color: t.primary),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            data.value,
            style: TextStyle(
              color: t.text,
              fontSize: 30,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(data.context, style: TextStyle(color: t.muted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Expanded(
      child: Material(
        color: t.tint,
        borderRadius: BorderRadius.circular(AppRadii.control),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.control),
          onTap: onTap,
          child: SizedBox(
            height: 84,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 24, color: t.primary),
                const SizedBox(height: 10),
                Text(
                  label,
                  style: TextStyle(
                    color: t.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session});
  final AuthSession session;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Current session',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              const StatusPill(label: 'Signed in', tone: AppTone.success),
            ],
          ),
          const SizedBox(height: 6),
          KeyValueRow('Company', session.companyId),
          KeyValueRow('Branch', session.branchId),
          KeyValueRow('Role', session.roleName),
        ],
      ),
    );
  }
}

class _Activity {
  const _Activity({
    required this.icon,
    required this.title,
    required this.meta,
    required this.stamp,
  });
  final IconData icon;
  final String title;
  final String meta;
  final String stamp;
}

class _ActivityList extends StatelessWidget {
  const _ActivityList({required this.items});
  final List<_Activity> items;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (items.isEmpty) {
      return AppCard(
        child: Text(
          'No open counts or picks right now.',
          style: TextStyle(color: t.muted, fontSize: 14),
        ),
      );
    }
    return AppCard(
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: t.bg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(items[i].icon, size: 18, color: t.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        items[i].title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        items[i].meta,
                        style: TextStyle(color: t.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
