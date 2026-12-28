import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../../shared/widgets/totals_panel.dart';
import '../../domain/entities/stock_count_line.dart';
import 'variance_badge.dart';

/// Last look before stock changes. Pops `true` when the user submits.
class VarianceReviewPage extends StatelessWidget {
  const VarianceReviewPage({super.key, required this.lines, required this.document, required this.warehouse});

  final List<StockCountLine> lines;

  /// Under the title: the count's number and warehouse.
  final String document;
  final String warehouse;

  @override
  Widget build(BuildContext context) {
    final short = lines.where((line) => varianceOf(line) == Variance.short).toList();
    final excess = lines.where((line) => varianceOf(line) == Variance.excess).toList();
    final differ = [...short, ...excess];
    final match = lines.length - differ.length;
    double units(List<StockCountLine> list) => list.fold(0, (sum, line) => sum + line.variance!);

    return AppPageScaffold(
      currentPath: '/stock-counts',
      title: 'Review count',
      subtitle: document,
      showBack: true,
      showBottomNav: false,
      bottomBar: BottomActions(
        children: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const FittedBox(child: Text('Back to count', maxLines: 1)),
          ),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Update stock')),
        ],
      ),
      body: GroupedListView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
        header: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            children: [
              TotalsPanel(
                totals: [
                  (key: null, label: 'To check', value: '${differ.length}', icon: Icons.report_problem_outlined),
                  (key: null, label: 'Short', value: formatSignedQty(units(short)), icon: Icons.trending_down_rounded),
                  (key: null, label: 'Excess', value: formatSignedQty(units(excess)), icon: Icons.trending_up_rounded),
                  (
                    key: null,
                    label: 'Net units',
                    value: formatSignedQty(units(differ)),
                    icon: Icons.compare_arrows_rounded,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              differ.isEmpty
                  ? const BannerCard(
                      tone: AppTone.success,
                      icon: Icons.check_circle_outline_rounded,
                      title: 'Everything matches',
                      message: 'No stock will change.',
                    )
                  : BannerCard(
                      tone: AppTone.warning,
                      icon: Icons.warning_amber_rounded,
                      title: 'Stock in $warehouse changes for ${_products(differ.length)}',
                      message: '${short.length} down, ${excess.length} up. This cannot be undone from the app.',
                    ),
            ],
          ),
        ),
        itemCount: differ.length,
        itemBuilder: (_, index, place) => _row(context, differ[index], place),
        footer: match == 0 || differ.isEmpty
            ? null
            : Padding(
                padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
                child: Text(
                  match == 1 ? '1 product matches and stays as it is' : '$match products match and stay as they are',
                  style: TextStyle(color: context.tokens.muted, fontSize: 13),
                ),
              ),
      ),
    );
  }

  Widget _row(BuildContext context, StockCountLine line, RowPlace place) {
    final t = context.tokens;
    return GroupedRow(
      first: place.first,
      last: place.last,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.productTitle.isEmpty ? line.productCode : line.productTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(line.productCode, style: TextStyle(color: t.muted, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Semantics(
                label: 'From ${formatQty(line.compQty!)} to ${formatQty(line.countQty)}',
                excludeSemantics: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(formatQty(line.compQty!), style: TextStyle(color: t.muted, fontSize: 15)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(Icons.arrow_forward_rounded, size: 14, color: t.muted),
                    ),
                    Text(formatQty(line.countQty), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              VarianceLabel(line: line, pill: true),
            ],
          ),
        ],
      ),
    );
  }
}

String _products(int count) => count == 1 ? '1 product' : '$count products';
