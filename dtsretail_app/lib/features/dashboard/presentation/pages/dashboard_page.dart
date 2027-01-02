import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../../../shared/widgets/voice/voice_guide.dart';
import '../../../../shared/widgets/warehouse_picker_sheet.dart';
import '../../../authentication/domain/entities/auth_session.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../notifications/presentation/providers/notification_providers.dart';
import '../../../quick_add/presentation/quick_add_doc_button.dart';
import '../../../notifications/presentation/widgets/alerts_action.dart';
import '../../../pos_shift/presentation/providers/pos_shift_providers.dart';
import '../../../stock_count/presentation/providers/stock_count_providers.dart';
import '../../../stock_pick/presentation/providers/stock_pick_providers.dart';
import '../providers/dashboard_providers.dart';
import '../../../guided_tour/guided_tour.dart';
import '../../../search/global_search_page.dart';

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

// Month is the 30 days ending today, so it is never empty on the 1st. A server without
// Rolling periods ending today. A server without them falls back to another
// range, and the date range under the figure says which.
const _periods = [('today', 'Today'), ('last7', 'Last 7D'), ('last30', 'Last 30D')];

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

    String count(AsyncValue<int> v, [String unit = '']) => v.asData == null ? '—' : '${v.asData!.value}$unit';

    final pos = overview.asData?.value['pos'] as Map<String, dynamic>?;
    final sales = overview.asData?.value['sales'] as Map<String, dynamic>?;
    final alerts = (pos?['stockAlerts'] as List?)?.cast<Map<String, dynamic>>() ?? const [];

    final quickActions = Row(
      children: [
        _QuickAction(
          icon: Icons.fact_check_outlined,
          label: 'New count',
          onTap: () => _startDocument(session, 'Start count', '/stock-counts/new'),
        ),
        const SizedBox(width: 8),
        _QuickAction(icon: Icons.move_to_inbox_outlined, label: 'Receive', onTap: () => context.go('/receive')),
        const SizedBox(width: 8),
        _QuickAction(
          icon: Icons.local_shipping_outlined,
          label: 'New pick',
          onTap: () => _startDocument(session, 'Start pick', '/stock-picks/new'),
        ),
      ],
    );
    final salesCard = _SalesCard(
      pos: pos,
      sales: sales,
      period: _period,
      from: DateTime.tryParse(overview.asData?.value['from'] as String? ?? ''),
      to: DateTime.tryParse(overview.asData?.value['to'] as String? ?? ''),
      onPeriodChanged: (period) => setState(() => _period = period),
    );
    final loadError = [
      if (overview.hasError || summary.hasError)
        BannerCard(
          tone: AppTone.warning,
          icon: Icons.cloud_off_rounded,
          title: 'Some figures could not be loaded',
          message: '${overview.error ?? summary.error} Pull down to retry.',
        ),
    ];
    Widget stockLevel(String label, String key, IconData icon, AppTone tone, RowPlace place) {
      final value = summary.asData?.value[key] as num?;
      final needsLook = value != null && value > 0;
      return LinkRow(
        label: label,
        place: place,
        icon: icon,
        iconColor: needsLook ? toneColors(context, tone).$2 : null,
        trailing: StatusPill(
          label: value == null ? '—' : '${_compact(value)} ${value == 1 ? 'product' : 'products'}',
          tone: needsLook ? tone : AppTone.neutral,
        ),
      );
    }

    final needsAttention = _Section(
      title: 'Needs attention',
      rows: [
        (place) =>
            stockLevel('Negative stock', 'negativeStockProducts', Icons.error_outline_rounded, AppTone.danger, place),
        (place) => stockLevel('Low stock', 'lowStockProducts', Icons.inventory_2_outlined, AppTone.warning, place),
        (place) => LinkRow(
          label: 'To be received',
          place: place,
          icon: Icons.move_to_inbox_outlined,
          trailing: StatusPill(
            label: overview.hasValue
                ? '${figure(overview, 'pendingUnits', 'receiving')} units · '
                      '${figure(overview, 'openPurchaseOrders', 'receiving')} POs'
                : '—',
            tone: AppTone.info,
          ),
          onTap: () => context.go('/receive'),
        ),
      ],
    );
    final inProgress = _Section(
      title: 'In progress',
      rows: [
        (place) => LinkRow(
          label: 'Stock counts',
          place: place,
          icon: Icons.fact_check_outlined,
          value: count(countsOpen.whenData((r) => r.totalElements), ' open'),
          onTap: () => context.go('/stock-counts'),
        ),
        (place) => LinkRow(
          label: 'Stock picks',
          place: place,
          icon: Icons.local_shipping_outlined,
          value: count(picksOpen.whenData((r) => r.totalElements), ' open'),
          onTap: () => context.go('/stock-picks'),
        ),
        (place) => LinkRow(
          label: 'POS shifts today',
          place: place,
          icon: Icons.desktop_windows_outlined,
          value: count(shiftsToday),
          onTap: () => context.go('/pos-shifts'),
        ),
      ],
    );
    final stockValue = LinkRow(
      label: 'Stock value',
      place: (first: true, last: true, wide: false),
      icon: Icons.account_balance_wallet_outlined,
      value: summary.hasValue
          ? '${figure(summary, 'totalValue')} · ${figure(summary, 'productCount')} products'
          : '—',
    );
    final stockAlerts = [
      if (alerts.isNotEmpty)
        _Section(
          title: 'Stock alerts',
          rows: [
            for (final alert in alerts.take(5))
              (place) => LinkRow(
                label: '${alert['title'] ?? alert['code']}',
                place: place,
                trailing: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: StatusPill(
                    label: '${alert['qty']} left',
                    tone: ((alert['qty'] as num?) ?? 0) < 0 ? AppTone.danger : AppTone.warning,
                  ),
                ),
                onTap: () => context.push(
                  Uri(path: '/products', queryParameters: {'barcode': '${alert['code']}'}).toString(),
                ),
              ),
          ],
        ),
    ];

    return GuidedTourHost(
      afterFirstVisit: () => offerVoiceGuide(context, ref),
      child: AppPageScaffold(
        currentPath: '/dashboard',
        title: '$_salutation, ${session.firstName}',
        trailing: [alertsAction(context, ref)],
        floatingActionButton: const QuickAddDocButton(),
        floatingActionButtonLocation: quickAddTabLocation,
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
            padding: EdgeInsets.fromLTRB(12, 10, 12, 20),
            children: [
              const GlobalSearchBar(),
              const SizedBox(height: 10),
              quickActions,
              const SizedBox(height: 10),
              PanelColumns(
                left: [salesCard, ...loadError, needsAttention],
                right: [inProgress, stockValue, ...stockAlerts],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _salutation => switch (DateTime.now().hour) {
    < 12 => 'Morning',
    < 17 => 'Afternoon',
    _ => 'Evening',
  };

  /// A new count or pick needs its warehouse first.
  Future<void> _startDocument(AuthSession session, String confirmLabel, String path) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => WarehousePickerSheet(
      companyId: session.companyId,
      branchId: session.branchId,
      confirmLabel: confirmLabel,
      onWarehouseSelected: (code) =>
          context.push(Uri(path: path, queryParameters: {'whseCode': code}).toString()),
    ),
  );
}

String _compact(num value) => NumberFormat.compact().format(value);

/// A titled group of rows.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows});

  final String title;
  final List<Widget Function(RowPlace place)> rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(padding: const EdgeInsets.fromLTRB(2, 2, 2, 8), child: SectionHeading(title)),
      GroupedRows(itemCount: rows.length, itemBuilder: (_, index, place) => rows[index](place)),
    ],
  );
}

/// POS takings for the chosen period, with sales orders and the change on the
/// period before.
class _SalesCard extends StatelessWidget {
  const _SalesCard({
    required this.pos,
    required this.sales,
    required this.period,
    required this.onPeriodChanged,
    this.from,
    this.to,
  });

  final Map<String, dynamic>? pos;
  final Map<String, dynamic>? sales;
  final String period;

  /// First and last day the server counted: Last 7D and Last 30D end today.
  final DateTime? from;
  final DateTime? to;
  final ValueChanged<String> onPeriodChanged;

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat('#,##0.00');
    final takings = pos?['gross'] as num?;
    final bills = pos?['bills'] as num?;
    final orders = sales?['gross'] as num?;
    final previous = sales?['previousGross'] as num?;
    final change = orders != null && previous != null && previous > 0 ? (orders - previous) / previous * 100 : null;
    const small = TextStyle(color: Colors.white, fontSize: 13);
    final range = _rangeLabel(period, from, to);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('POS sales', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
              ),
              // Shrinks on narrow phones instead of running off the card.
              Flexible(
                flex: 3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: _PeriodSwitch(selected: period, onChanged: onPeriodChanged),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 10,
            children: [
              Text(
                takings == null ? '—' : money.format(takings),
                style: const TextStyle(color: Colors.white, fontSize: 28, height: 1.2, fontWeight: FontWeight.w800),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  '${bills ?? '—'} ${bills == 1 ? 'bill' : 'bills'}${range == null ? '' : ' · $range'}',
                  style: small,
                ),
              ),
            ],
          ),
          Divider(color: Colors.white.withValues(alpha: .3), height: 17),
          Row(
            children: [
              Expanded(
                child: Text(
                  change == null
                      ? 'Sales orders'
                      : 'Sales orders · ${change >= 0 ? 'up' : 'down'} ${change.abs().toStringAsFixed(0)}%',
                  style: small,
                ),
              ),
              Text(
                orders == null ? '—' : money.format(orders),
                style: small.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "1 Jan only" or "28 Dec – 1 Jan", so a small month-to-date figure is not read as
/// the whole month. Nothing for Today, where the switch already says it.
String? _rangeLabel(String period, DateTime? from, DateTime? to) {
  if (period == 'today' || from == null || to == null) return null;
  final day = DateFormat('d MMM');
  if (!from.isBefore(to)) return '${day.format(from)} only';
  final start = from.month == to.month && from.year == to.year ? DateFormat('d').format(from) : day.format(from);
  return '$start – ${day.format(to)}';
}

class _PeriodSwitch extends StatelessWidget {
  const _PeriodSwitch({required this.selected, required this.onChanged});

  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (value, label) in _periods)
        Semantics(
          button: true,
          selected: value == selected,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.small),
            onTap: () => onChanged(value),
            child: SizedBox(
              height: 44,
              child: Center(
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: value == selected ? Colors.white : null,
                    borderRadius: BorderRadius.circular(AppRadii.small),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: value == selected ? AppColors.primaryDark : Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});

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
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            child: Column(
              children: [
                Icon(icon, size: 22, color: t.primary),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.primary, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
