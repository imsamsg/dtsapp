import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../../authentication/domain/entities/auth_session.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../notifications/presentation/providers/notification_providers.dart';
import '../../../pos_shift/presentation/providers/pos_shift_providers.dart';
import '../../../stock_count/presentation/providers/stock_count_providers.dart';
import '../../../stock_pick/presentation/providers/stock_pick_providers.dart';
import '../providers/dashboard_providers.dart';
import '../../../guided_tour/guided_tour.dart';
import '../../../guided_tour/tour_targets.dart';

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

const _periods = [('today', 'Today'), ('week', 'Week'), ('month', 'Month')];

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  String _period = 'today';

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    if (authState is! AuthAuthenticated) return const SizedBox.shrink();
    final session = authState.session;
    final branch = (companyId: session.companyId, branchId: session.branchId);

    final overview = ref.watch(dashboardOverviewProvider(
      (companyId: session.companyId, branchId: session.branchId, period: _period),
    ));
    final summary = ref.watch(inventorySummaryProvider(branch));
    final countsOpen = ref.watch(stockCountSearchProvider(
      StockCountSearchQuery(companyId: session.companyId, branchId: session.branchId, status: 'OPEN'),
    ));
    final picksOpen = ref.watch(stockPickSearchProvider(
      StockPickSearchQuery(companyId: session.companyId, branchId: session.branchId, status: 'OPEN'),
    ));
    final shiftsToday = ref.watch(_todayShiftsProvider(branch));

    // A figure that is loading, refused or missing shows as a dash, never zero.
    String figure(AsyncValue<Map<String, dynamic>> source, String key, [String? section]) {
      final data = source.asData?.value;
      final map = section == null ? data : data?[section] as Map<String, dynamic>?;
      final value = map?[key] as num?;
      return value == null ? '—' : _compact(value);
    }

    String count(AsyncValue<int> v) => v.asData == null ? '—' : '${v.asData!.value}';

    final pos = overview.asData?.value['pos'] as Map<String, dynamic>?;
    final sales = overview.asData?.value['sales'] as Map<String, dynamic>?;
    final alerts = (pos?['stockAlerts'] as List?)?.cast<Map<String, dynamic>>() ?? const [];

    final salesCard = _SalesCard(pos: pos, sales: sales);
    final loadError = [
      if (overview.hasError || summary.hasError)
        BannerCard(
          tone: AppTone.warning,
          icon: Icons.cloud_off_rounded,
          title: 'Some figures could not be loaded',
          message: '${overview.error ?? summary.error} Pull down to retry.',
        ),
    ];
    final kpis = _KpiGrid(
      cards: [
        _KpiData('Stock value', figure(summary, 'totalValue'), '${figure(summary, 'productCount')} products',
            Icons.account_balance_wallet_outlined),
        _KpiData('Low stock', figure(summary, 'lowStockProducts'), 'need reorder', Icons.inventory_2_outlined),
        _KpiData('Pending receive', figure(overview, 'pendingUnits', 'receiving'), 'units not in stock',
            Icons.move_to_inbox_outlined),
        _KpiData('Open POs', figure(overview, 'openPurchaseOrders', 'receiving'), 'awaiting goods',
            Icons.receipt_long_outlined),
        _KpiData('Open counts', count(countsOpen.whenData((r) => r.totalElements)), 'in progress',
            Icons.fact_check_outlined),
        _KpiData('Open picks', count(picksOpen.whenData((r) => r.totalElements)), 'in progress',
            Icons.local_shipping_outlined),
        _KpiData("Today's shifts", count(shiftsToday), 'POS terminals', Icons.desktop_windows_outlined),
        _KpiData('Negative stock', figure(summary, 'negativeStockProducts'), 'need checking',
            Icons.error_outline_rounded),
      ],
    );
    final quickActions = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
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
              icon: Icons.move_to_inbox_outlined,
              label: 'Receive stock',
              onTap: () => context.go('/receive'),
            ),
            const SizedBox(width: 10),
            _QuickAction(
              icon: Icons.local_shipping_outlined,
              label: 'New pick',
              onTap: () => context.go('/stock-picks'),
            ),
          ],
        ),
      ],
    );
    final stockAlerts = [
      if (alerts.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            SectionHeading('Stock alerts', trailing: 'All products', onTrailingTap: () => context.go('/products')),
            const SizedBox(height: 12),
            for (final alert in alerts.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  onTap: () => context.push(
                    Uri(path: '/products', queryParameters: {'barcode': '${alert['code']}'}).toString(),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('${alert['title'] ?? alert['code']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(
                        label: '${alert['qty']} left',
                        tone: ((alert['qty'] as num?) ?? 0) < 0 ? AppTone.danger : AppTone.warning,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
    ];

    return GuidedTourHost(
      child: AppPageScaffold(
      currentPath: '/dashboard',
      eyebrow: 'DTS Retail / Operations',
      title: 'Overview',
      trailing: [
        AppHeaderAction(
          key: const Key('notifications_button'),
          tourTarget: TourTargetId.alerts,
          icon: Icons.notifications_none_rounded,
          label: 'Alerts',
          badge: ref.watch(unreadCountProvider).valueOrNull ?? 0,
          onPressed: () => context.push('/notifications'),
        ),
      ],
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardOverviewProvider);
          ref.invalidate(inventorySummaryProvider);
          ref.invalidate(stockCountSearchProvider);
          ref.invalidate(stockPickSearchProvider);
          ref.invalidate(_todayShiftsProvider);
          ref.invalidate(unreadCountProvider);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            _Greeting(session: session),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: [
                for (final (value, label) in _periods)
                  ChoiceChip(
                    label: Text(label),
                    selected: _period == value,
                    onSelected: (_) => setState(() => _period = value),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            PanelColumns(
              left: [salesCard, ...loadError, quickActions, ...stockAlerts],
              right: [kpis],
              single: [salesCard, ...loadError, kpis, quickActions, ...stockAlerts],
            ),
          ],
        ),
      ),
      ),
    );
  }
}

String _compact(num value) => NumberFormat.compact().format(value);

/// Headline POS takings, with sales orders and the change on the last period.
class _SalesCard extends StatelessWidget {
  const _SalesCard({required this.pos, required this.sales});

  final Map<String, dynamic>? pos;
  final Map<String, dynamic>? sales;

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat('#,##0.00');
    final takings = pos?['gross'] as num?;
    final orders = sales?['gross'] as num?;
    final previous = sales?['previousGross'] as num?;
    final change = orders != null && previous != null && previous > 0 ? (orders - previous) / previous * 100 : null;
    const faded = TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.card),
        gradient: const LinearGradient(
          colors: [AppColors.primaryFill, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('POS sales', style: faded),
          const SizedBox(height: 4),
          Text(
            takings == null ? '—' : money.format(takings),
            style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700),
          ),
          Text('${pos?['bills'] ?? '—'} bills', style: faded),
          const Divider(color: Colors.white24, height: 24),
          Row(
            children: [
              Expanded(
                child: Text('Sales orders ${orders == null ? '—' : money.format(orders)}', style: faded),
              ),
              if (change != null)
                Text('${change >= 0 ? '▲' : '▼'} ${change.abs().toStringAsFixed(0)}% vs previous', style: faded),
            ],
          ),
        ],
      ),
    );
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



