import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/empty_results_view.dart';
import '../../../shared/widgets/panel_columns.dart';
import '../../pos_shift/presentation/shift_format.dart';
import '../data/receive_repository.dart';
import '../domain/receive_models.dart';
import 'order_line_tile.dart';

/// What the user chose: order lines, or a code that is not on any open order.
typedef OpenOrdersResult = ({List<PoLine> lines, String? missingCode});

/// The supplier's open orders. Items load only for an order that is opened or
/// for a search.
class OpenOrdersPage extends ConsumerStatefulWidget {
  const OpenOrdersPage({
    super.key,
    required this.supplier,
    required this.currCode,
    required this.addedKeys,
    this.subtitle = '',
    this.initialSearch = '',
  });

  final SupplierKey supplier;
  final String currCode;

  /// The supplier and where the goods go.
  final String subtitle;

  /// Looked for as soon as the page opens.
  final String initialSearch;

  /// Order lines already on the receipt.
  final Set<String> addedKeys;

  @override
  ConsumerState<OpenOrdersPage> createState() => _OpenOrdersPageState();
}

class _OpenOrdersPageState extends ConsumerState<OpenOrdersPage> {
  late final _search = TextEditingController(text: widget.initialSearch);
  final Map<String, PoLine> _selected = {};
  final Map<String, Future<List<PoLine>>> _opened = {};
  Timer? _debounce;
  Future<List<PoLine>>? _found;

  String get _text => _search.text.trim();

  @override
  void initState() {
    super.initState();
    if (_text.isNotEmpty) _found = _lookUp();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    setState(() => _found = null);
    if (_text.isNotEmpty) _debounce = Timer(const Duration(milliseconds: 350), _find);
  }

  void _find() {
    _debounce?.cancel();
    if (_text.isEmpty) return;
    setState(() => _found = _lookUp());
  }

  Future<List<PoLine>> _lookUp() {
    final s = widget.supplier;
    return ref.read(receiveRepositoryProvider).findLines(s.companyId, s.branchId, s.suppCode, _text);
  }

  void _toggleOrder(String docNo) {
    final s = widget.supplier;
    setState(() {
      if (_opened.remove(docNo) == null) {
        _opened[docNo] = ref.read(receiveRepositoryProvider).orderLines(s.companyId, s.branchId, s.suppCode, docNo);
      }
    });
  }

  String? _blocked(PoLine line) =>
      orderLineBlock(line, currCode: widget.currCode, isAdded: widget.addedKeys.contains(line.key));

  void _toggleLine(PoLine line) => setState(() {
    if (_selected.remove(line.key) == null) _selected[line.key] = line;
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Purchase orders'),
            if (widget.subtitle.isNotEmpty)
              Text(
                widget.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.tokens.muted, fontSize: 12, fontWeight: FontWeight.w400),
              ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: AppSearchField(
              fieldKey: const Key('order_search'),
              controller: _search,
              hint: 'Search item, code or barcode',
              onChanged: _onSearchChanged,
              onSubmitted: (_) => _find(),
              onClear: _text.isEmpty
                  ? null
                  : () {
                      _search.clear();
                      _onSearchChanged('');
                    },
            ),
          ),
          Expanded(child: _text.isEmpty ? _orders() : _results()),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: FilledButton(
            onPressed: _selected.isEmpty
                ? null
                : () => Navigator.of(context).pop((lines: _selected.values.toList(), missingCode: null)),
            child: Text(switch (_selected.length) {
              0 => 'Select items to add',
              1 => 'Add 1 item',
              final count => 'Add $count items',
            }),
          ),
        ),
      ),
    );
  }

  Widget _orders() {
    return ref
        .watch(openOrdersProvider(widget.supplier))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) =>
              AppErrorView(message: '$error', onRetry: () => ref.invalidate(openOrdersProvider(widget.supplier))),
          data: (orders) => orders.isEmpty
              ? const EmptyResultsView(message: 'This supplier has no open orders.')
              : CardListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  gap: 8,
                  equalHeight: false,
                  itemCount: orders.length,
                  itemBuilder: (_, index) => _orderCard(orders[index]),
                ),
        );
  }

  Widget _orderCard(OpenOrder order) {
    final t = context.tokens;
    final lines = _opened[order.docNo];
    final currency = order.currCode.isEmpty ? widget.currCode : order.currCode;
    return AppCard(
      key: ValueKey(order.docNo),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => _toggleOrder(order.docNo),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(order.docNo, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (order.date case final date?) formatDay(date),
                            '${order.lines} ${order.lines == 1 ? 'item' : 'items'} due',
                            if (order.reference.isNotEmpty) order.reference,
                          ].join(' · '),
                          style: TextStyle(color: t.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '$currency ${formatAmount(order.subTotal)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Icon(lines == null ? Icons.expand_more_rounded : Icons.expand_less_rounded, color: t.muted),
                ],
              ),
            ),
          ),
          if (lines != null) ...[
            Divider(height: 1, color: t.border),
            _lineList(
              lines,
              allowAll: true,
              onRetry: () => setState(() {
                _opened.remove(order.docNo);
                _toggleOrder(order.docNo);
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _results() {
    final found = _found;
    if (found == null) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      children: [
        AppCard(
          padding: EdgeInsets.zero,
          child: _lineList(found, allowAll: false, onRetry: _find, onMissing: _text),
        ),
      ],
    );
  }

  Widget _lineList(
    Future<List<PoLine>> future, {
    required bool allowAll,
    required VoidCallback onRetry,
    String? onMissing,
  }) {
    return FutureBuilder<List<PoLine>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Text('${snapshot.error}', textAlign: TextAlign.center),
                TextButton(onPressed: onRetry, child: const Text('Try again')),
              ],
            ),
          );
        }
        final lines = snapshot.data!;
        if (lines.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  onMissing == null
                      ? 'Nothing is due on this order any more.'
                      : 'No open order from this supplier has "$onMissing".',
                  textAlign: TextAlign.center,
                ),
                if (onMissing != null) ...[
                  const SizedBox(height: 12),
                  TintedButton(
                    label: 'Add code $onMissing without an order',
                    onPressed: () => Navigator.of(context).pop((lines: const <PoLine>[], missingCode: onMissing)),
                  ),
                ],
              ],
            ),
          );
        }
        final free = [
          for (final l in lines)
            if (_blocked(l) == null) l,
        ];
        final allSelected = free.isNotEmpty && free.every((l) => _selected.containsKey(l.key));
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (allowAll)
                Row(
                  children: [
                    Expanded(child: _OrderUnits(lines: lines)),
                    if (free.length > 1)
                      TextButton(
                        onPressed: () => setState(() {
                          for (final l in free) {
                            allSelected ? _selected.remove(l.key) : _selected[l.key] = l;
                          }
                        }),
                        child: Text(allSelected ? 'Clear all' : 'Select all ${free.length}'),
                      ),
                  ],
                ),
              for (final (index, line) in lines.indexed) ...[
                if (index > 0) Divider(height: 1, color: context.tokens.border),
                OrderLineTile(
                  key: ValueKey(line.key),
                  line: line,
                  currCode: widget.currCode,
                  blockedReason: _blocked(line),
                  selected: _selected.containsKey(line.key),
                  showOrder: !allowAll,
                  onTap: () => _toggleLine(line),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// What is still due on an order, and how much of it another unfinished
/// receipt holds.
class _OrderUnits extends StatelessWidget {
  const _OrderUnits({required this.lines});

  final List<PoLine> lines;

  @override
  Widget build(BuildContext context) {
    double units(Iterable<PoLine> of) => of.fold(0, (sum, line) => sum + line.outstandingQty);
    final due = units(lines);
    final held = units(lines.where((line) => line.lockedBy != null));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        held == 0
            ? '${formatQuantity(due)} ${due == 1 ? 'unit' : 'units'} due'
            : '${formatQuantity(due)} due · ${formatQuantity(due - held)} ready · ${formatQuantity(held)} held',
        style: TextStyle(
          color: held == 0 ? context.tokens.muted : context.tokens.warningFg,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
