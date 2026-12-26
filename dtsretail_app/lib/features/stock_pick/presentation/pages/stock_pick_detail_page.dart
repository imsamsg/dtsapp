// lib/features/stock_pick/presentation/pages/stock_pick_detail_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/info_section_card.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../domain/entities/stock_pick_line.dart';
import '../providers/stock_pick_providers.dart';
import '../widgets/stock_pick_status_chip.dart';

class StockPickDetailPage extends ConsumerWidget {
  const StockPickDetailPage({super.key, required this.companyId, required this.branchId, required this.stockPickId});

  final String companyId;
  final String branchId;
  final String stockPickId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final args = (companyId: companyId, branchId: branchId, stockPickId: stockPickId);
    final detailAsync = ref.watch(stockPickDetailProvider(args));
    final isOpen = detailAsync.asData?.value.isOpen ?? false;

    return AppPageScaffold(
      currentPath: '/stock-picks',
      eyebrow: 'Stock pick',
      title: stockPickId,
      showBack: true,
      trailing: [
        if (isOpen)
          AppHeaderAction(
            icon: Icons.delete_outline,
            label: 'Delete',
            onPressed: () => _confirmDelete(context, ref),
          ),
        if (isOpen)
          AppHeaderAction(
            icon: Icons.edit_outlined,
            label: 'Edit',
            onPressed: () => context.push('/stock-picks/new?companyId=$companyId&branchId=$branchId&stockPickId=$stockPickId'),
          ),
      ],
      body: detailAsync.when(
        data: (stockPick) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            PanelColumns(
              left: [_StatusBanner(status: stockPick.status, isOpen: stockPick.isOpen)],
              right: [
                InfoSectionCard(
                  title: 'Details',
                  rows: [
                    ('Warehouse', stockPick.whseCode),
                    ('Last updated', stockPick.dateUpdated),
                    ('Total Qty', stockPick.totalQty.toStringAsFixed(1)),
                    ('Total Value', stockPick.totalNettPrice.toStringAsFixed(2)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),
            SectionHeading('Lines', trailing: '${stockPick.lines.length} lines'),
            const SizedBox(height: 12),
            CardGrid(children: [for (final line in stockPick.lines) _LineRow(line: line)]),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorView(
          message: error is ApiException ? error.message : 'An unexpected error occurred.',
          onRetry: () => ref.invalidate(stockPickDetailProvider(args)),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showAppDialog<bool>(
      context,
      icon: Icons.delete_outline,
      tone: AppTone.danger,
      title: 'Delete this stock pick?',
      message: 'This cannot be undone.',
      actions: [
        Builder(
          builder: (context) => FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.tokens.dangerFg),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ),
        Builder(
          builder: (context) => TintedButton(label: 'Cancel', onPressed: () => Navigator.of(context).pop(false)),
        ),
      ],
    );
    if (confirmed != true) return;

    try {
      await ref.read(deleteStockPickUsecaseProvider)(companyId: companyId, branchId: branchId, stockPickId: stockPickId);
      ref.invalidate(stockPickSearchProvider);
      if (context.mounted) Navigator.of(context).pop();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to delete: $error')));
      }
    }
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.status, required this.isOpen});

  final String status;
  final bool isOpen;

  @override
  Widget build(BuildContext context) {
    return BannerCard(
      tone: stockPickStatusTone(status),
      icon: isOpen ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
      title: 'STATUS: $status',
      message: isOpen ? 'This pick can still be edited.' : 'This pick is locked and can no longer be edited.',
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line});

  final StockPickLine line;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.productTitle, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 2),
                Text(line.productCode, style: TextStyle(color: t.muted, fontSize: 12)),
              ],
            ),
          ),
          Text('Qty: ${line.qty}', style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
