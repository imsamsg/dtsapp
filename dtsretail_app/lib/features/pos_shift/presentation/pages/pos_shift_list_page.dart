import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../../shared/widgets/totals_panel.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/pos_shift.dart';
import '../../domain/entities/pos_terminal.dart';
import '../providers/pos_shift_list_notifier.dart';
import '../providers/pos_shift_providers.dart';
import '../shift_format.dart';
import '../widgets/pos_shift_card.dart';

class PosShiftListPage extends ConsumerStatefulWidget {
  const PosShiftListPage({super.key});

  @override
  ConsumerState<PosShiftListPage> createState() => _PosShiftListPageState();
}

class _PosShiftListPageState extends ConsumerState<PosShiftListPage> {
  final _scrollController = ScrollController();
  String? _terminalId;
  DateRangePreset _preset = DateRangePreset.today;
  late DateTime _fromDate;
  late DateTime _toDate;

  static const _presetLabels = {
    DateRangePreset.today: 'Today',
    DateRangePreset.last7Days: '7 Days',
    DateRangePreset.last30Days: '30 Days',
    DateRangePreset.custom: 'Custom',
  };

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);
    _fromDate = todayStart;
    _toDate = todayStart;
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 300) {
      final companyId = _companyId();
      if (companyId != null) {
        ref.read(posShiftListProvider(_query(companyId)).notifier).loadMore();
      }
    }
  }

  String? _companyId() {
    final authState = ref.read(authStateProvider);
    return authState is AuthAuthenticated ? authState.session.companyId : null;
  }

  PosShiftSearchQuery _query(String companyId) {
    final authState = ref.read(authStateProvider);
    final branchId = authState is AuthAuthenticated ? authState.session.branchId : '';
    return PosShiftSearchQuery(
      companyId: companyId,
      branchId: branchId,
      terminalId: _terminalId,
      fromDate: _fromDate,
      toDate: _toDate,
    );
  }

  void _applyPreset(DateRangePreset preset) {
    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);
    setState(() {
      _preset = preset;
      switch (preset) {
        case DateRangePreset.today:
          _fromDate = todayStart;
          _toDate = todayStart;
        case DateRangePreset.last7Days:
          _fromDate = todayStart.subtract(const Duration(days: 6));
          _toDate = todayStart;
        case DateRangePreset.last30Days:
          _fromDate = todayStart.subtract(const Duration(days: 29));
          _toDate = todayStart;
        case DateRangePreset.custom:
          break;
      }
    });
  }

  Future<void> _pickFromDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fromDate,
      firstDate: DateTime(2020),
      lastDate: _toDate,
    );
    if (picked != null) setState(() => _fromDate = picked);
  }

  Future<void> _pickToDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _toDate,
      firstDate: _fromDate,
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _toDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    if (authState is! AuthAuthenticated) return const SizedBox.shrink();
    final session = authState.session;

    final query = _query(session.companyId);
    final state = ref.watch(posShiftListProvider(query));
    final terminalsAsync = ref.watch(
      terminalsByBranchProvider((companyId: session.companyId, branchId: session.branchId)),
    );
    final terminals = terminalsAsync.asData?.value ?? const <PosTerminal>[];
    final terminalName = _terminalId == null
        ? 'All terminals'
        : terminals.where((t) => t.terminalId == _terminalId).map((t) => t.displayName).firstOrNull ?? _terminalId!;

    return AppPageScaffold(
      currentPath: '/pos-shifts',
      title: 'POS shifts',
      trailing: [AppHeaderAction(icon: Icons.tune_rounded, label: 'Filters', onPressed: () => _openFilters(terminals))],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: _FilterPill(
                    icon: Icons.keyboard_arrow_down_rounded,
                    label: terminalName,
                    onTap: () => _openFilters(terminals),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _FilterPill(
                    icon: Icons.calendar_month_outlined,
                    label: formatDateRange(_fromDate, _toDate),
                    onTap: () => _openFilters(terminals),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody(state, query)),
        ],
      ),
    );
  }

  Future<void> _openFilters(List<PosTerminal> terminals) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          void update(VoidCallback fn) {
            setState(fn);
            setSheetState(() {});
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Filter POS shifts', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String?>(
                    initialValue: _terminalId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Terminal'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All Terminals', overflow: TextOverflow.ellipsis),
                      ),
                      for (final t in terminals)
                        DropdownMenuItem(
                          value: t.terminalId,
                          child: Text(t.displayName, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (value) => update(() => _terminalId = value),
                  ),
                  const SizedBox(height: 14),
                  const Text('Date range', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  SegmentedTabs(
                    labels: [for (final preset in DateRangePreset.values) _presetLabels[preset]!],
                    selected: DateRangePreset.values.indexOf(_preset),
                    onChanged: (i) {
                      _applyPreset(DateRangePreset.values[i]);
                      setSheetState(() {});
                    },
                  ),
                  if (_preset == DateRangePreset.custom) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              await _pickFromDate();
                              setSheetState(() {});
                            },
                            child: Text('From: ${formatDateRange(_fromDate, _fromDate)}'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              await _pickToDate();
                              setSheetState(() {});
                            },
                            child: Text('To: ${formatDateRange(_toDate, _toDate)}'),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(onPressed: () => Navigator.of(sheetContext).pop(), child: const Text('Show shifts')),
                  const SizedBox(height: 10),
                  TintedButton(
                    label: 'Reset filters',
                    onPressed: () {
                      update(() => _terminalId = null);
                      _applyPreset(DateRangePreset.today);
                      setSheetState(() {});
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody(PosShiftListState state, PosShiftSearchQuery query) {
    if (state.error != null) {
      return AppErrorView(
        title: "Couldn't load shifts",
        message: state.error is ApiException
            ? (state.error as ApiException).message
            : 'Unable to load POS shifts. Please try again.',
        onRetry: () => ref.invalidate(posShiftListProvider(query)),
      );
    }
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.visibleItems.isEmpty) {
      return EmptyResultsView(
        icon: Icons.desktop_windows_outlined,
        title: 'No shifts found',
        message: 'There are no shifts for this date range. Try another date or clear the terminal filter.',
        actions: [
          FilledButton.icon(
            onPressed: () {
              setState(() => _terminalId = null);
              _applyPreset(DateRangePreset.today);
            },
            icon: const Icon(Icons.filter_alt_off_outlined, size: 20),
            label: const Text('Clear filters'),
          ),
        ],
      );
    }
    final totalSales = state.allItems.fold<double>(0, (sum, s) => sum + s.totalSales);
    final totalBills = state.allItems.fold<int>(0, (sum, s) => sum + s.totalBills);
    final openNow = state.allItems.where((s) => s.isOpen).length;
    return RefreshIndicator(
      onRefresh: () => ref.read(posShiftListProvider(query).notifier).refresh(),
      child: ListView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
        children: [
          TotalsPanel(
            totals: [
              (key: null, label: 'Shifts', value: '${state.allItems.length}', icon: Icons.schedule_rounded),
              (key: null, label: 'Open now', value: '$openNow', icon: Icons.lock_open_rounded),
              (key: null, label: 'Total sales', value: formatMoney(totalSales), icon: Icons.point_of_sale_rounded),
            ],
          ),
          for (final MapEntry(key: day, value: shifts) in _byDay(state.visibleItems).entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
              child: SectionHeading(
                _dayHeading(day),
                trailing: formatMoney(
                  state.allItems.where((s) => s.shiftDateStr == day).fold(0, (sum, s) => sum + s.totalSales),
                ),
              ),
            ),
            GroupedRows(
              itemCount: shifts.length,
              itemBuilder: (context, index, place) => PosShiftCard(
                shift: shifts[index],
                place: place,
                onTap: () => context.push('/pos-shifts/detail', extra: shifts[index]),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
            child: Text(
              '$totalBills ${totalBills == 1 ? 'transaction' : 'transactions'} across '
              '${state.allItems.length} ${state.allItems.length == 1 ? 'shift' : 'shifts'}',
              style: TextStyle(color: context.tokens.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  /// In the order the server sent them.
  Map<String, List<PosShift>> _byDay(List<PosShift> shifts) {
    final days = <String, List<PosShift>>{};
    for (final shift in shifts) {
      (days[shift.shiftDateStr] ??= []).add(shift);
    }
    return days;
  }

  String _dayHeading(String day) {
    final date = DateTime.tryParse(day);
    return date == null ? day : formatDayHeading(date);
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.control),
        side: BorderSide(color: t.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.control),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 18, color: t.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
