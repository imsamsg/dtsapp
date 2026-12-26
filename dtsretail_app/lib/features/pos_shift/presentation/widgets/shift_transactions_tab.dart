import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/services/barcode_scanner_service.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../domain/entities/shift_bill.dart';
import '../shift_format.dart';
import 'shift_bill_card.dart';

class ShiftTransactionsTab extends ConsumerStatefulWidget {
  const ShiftTransactionsTab({super.key, required this.bills, required this.onRetry});

  final AsyncValue<List<ShiftBill>> bills;
  final VoidCallback onRetry;

  @override
  ConsumerState<ShiftTransactionsTab> createState() => _ShiftTransactionsTabState();
}

class _ShiftTransactionsTabState extends ConsumerState<ShiftTransactionsTab> {
  final _search = TextEditingController();

  /// Receipts the user opened or closed by hand since the search last changed.
  final _toggled = <String, bool>{};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String get _query => _search.text.trim();

  /// A search that hit a product opens the receipt so the product is visible.
  bool _isExpanded(ShiftBill bill) =>
      _toggled[bill.transId] ?? (_query.isNotEmpty && bill.lines.any((line) => line.matches(_query)));

  void _setQuery(String value) {
    if (_search.text != value) _search.text = value;
    setState(_toggled.clear);
  }

  Future<void> _scan() async {
    final barcode = await ref.read(barcodeScannerServiceProvider).scan(context);
    if (barcode != null && mounted) _setQuery(barcode);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: AppSearchField(
            fieldKey: const Key('shift_transaction_search'),
            hint: 'Receipt, code, barcode or title',
            controller: _search,
            onChanged: _setQuery,
            onClear: _search.text.isEmpty ? null : () => _setQuery(''),
            onScan: _scan,
          ),
        ),
        Expanded(
          child: widget.bills.when(
            // Keep the list during a pull to refresh; show progress when retrying an error.
            skipLoadingOnRefresh: widget.bills.hasValue,
            data: _buildList,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => AppErrorView(
              title: "Couldn't load transactions",
              message: error is ApiException ? error.message : 'An unexpected error occurred.',
              onRetry: widget.onRetry,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildList(List<ShiftBill> bills) {
    if (bills.isEmpty) {
      return const EmptyResultsView(
        icon: Icons.receipt_long_outlined,
        title: 'No transactions yet',
        message: 'Receipts appear here once this shift makes a sale.',
      );
    }
    final matches = bills.where((bill) => bill.matches(_query)).toList();
    if (matches.isEmpty) {
      return EmptyResultsView(
        icon: Icons.search_off_rounded,
        title: 'No matching receipts',
        message: 'Nothing in this shift matches "$_query".',
      );
    }
    final total = matches.fold(0.0, (sum, bill) => sum + bill.total);
    return ListView.separated(
      key: const PageStorageKey('shift_transactions'),
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      itemCount: matches.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        if (i == 0) return _ResultLine(shown: matches.length, all: bills.length, total: total);
        final bill = matches[i - 1];
        final expanded = _isExpanded(bill);
        return ShiftBillCard(
          key: ValueKey(bill.transId),
          bill: bill,
          expanded: expanded,
          query: _query,
          onToggle: () => setState(() => _toggled[bill.transId] = !expanded),
        );
      },
    );
  }
}

class _ResultLine extends StatelessWidget {
  const _ResultLine({required this.shown, required this.all, required this.total});

  final int shown;
  final int all;
  final double total;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(color: context.tokens.muted, fontSize: 12, fontWeight: FontWeight.w600);
    final noun = all == 1 ? 'receipt' : 'receipts';
    return Row(
      children: [
        Expanded(child: Text(shown == all ? '$all $noun' : '$shown of $all $noun', style: style)),
        Text(formatMoney(total), style: style),
      ],
    );
  }
}
