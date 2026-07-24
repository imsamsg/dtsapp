// lib/features/stock_pick/presentation/pages/stock_pick_detail_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/info_section_card.dart';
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

    return Scaffold(
      appBar: AppBar(
        title: Text(stockPickId),
        actions: [
          detailAsync.maybeWhen(
            data: (stockPick) => stockPick.isOpen
                ? IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _confirmDelete(context, ref),
                  )
                : const SizedBox.shrink(),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: detailAsync.when(
        data: (stockPick) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _StatusBanner(status: stockPick.status, isOpen: stockPick.isOpen),
            const SizedBox(height: 16),
            InfoSectionCard(
              title: 'Details',
              rows: [
                ('Warehouse', stockPick.whseCode),
                ('Last updated', stockPick.dateUpdated),
                ('Total Qty', stockPick.totalQty.toStringAsFixed(1)),
                ('Total Value', stockPick.totalNettPrice.toStringAsFixed(2)),
              ],
            ),
            const SizedBox(height: 20),
            Text('Lines', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final line in stockPick.lines) _LineRow(line: line),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorView(
          message: error is ApiException ? error.message : 'An unexpected error occurred.',
          onRetry: () => ref.invalidate(stockPickDetailProvider(args)),
        ),
      ),
      floatingActionButton: detailAsync.maybeWhen(
        data: (stockPick) => stockPick.isOpen
            ? FloatingActionButton.extended(
                onPressed: () => context.push('/stock-picks/new?companyId=$companyId&branchId=$branchId&stockPickId=$stockPickId'),
                icon: const Icon(Icons.edit),
                label: const Text('Edit'),
              )
            : null,
        orElse: () => null,
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this stock pick?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Delete')),
        ],
      ),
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
    final color = stockPickStatusColor(status);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Row(
        children: [
          Icon(isOpen ? Icons.lock_open : Icons.lock, color: color, size: 20),
          const SizedBox(width: 8),
          Text(
            'STATUS: $status',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
        ],
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line});

  final StockPickLine line;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 1))],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.productTitle, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(line.productCode, style: const TextStyle(color: AppColors.neutral, fontSize: 12)),
              ],
            ),
          ),
          Text('Qty: ${line.qty}', style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
