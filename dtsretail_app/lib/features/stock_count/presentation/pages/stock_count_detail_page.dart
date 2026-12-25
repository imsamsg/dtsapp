import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/info_section_card.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/stock_count_line.dart';
import '../providers/stock_count_providers.dart';
import '../widgets/stock_count_status_chip.dart';
import '../widgets/variance_badge.dart';

class StockCountDetailPage extends ConsumerWidget {
  const StockCountDetailPage({super.key, required this.companyId, required this.branchId, required this.stockcntId});

  final String companyId;
  final String branchId;
  final String stockcntId;

  Future<void> _updateStock(BuildContext context, WidgetRef ref) async {
    final auth = ref.read(authStateProvider);
    if (auth is! AuthAuthenticated) return;
    final confirmed = await showAppDialog<bool>(
      context,
      icon: Icons.warning_amber_rounded,
      tone: AppTone.warning,
      title: 'Update stock?',
      message: 'Warehouse stock changes by each line variance. This cannot be undone from the app.',
      actions: [
        Builder(builder: (c) => FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Update stock'))),
        Builder(builder: (c) => OutlinedButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancel'))),
      ],
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(stockCountRepositoryProvider).postStock(
        companyId: companyId,
        branchId: branchId,
        stockcntId: stockcntId,
        userId: auth.session.loginId,
      );
      messenger.showSnackBar(const SnackBar(content: Text('Stock updated')));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('Stock was not updated: $error')));
    }
    ref.invalidate(stockCountDetailProvider);
    ref.invalidate(stockCountSearchProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final args = (companyId: companyId, branchId: branchId, stockcntId: stockcntId);
    final detailAsync = ref.watch(stockCountDetailProvider(args));
    final isOpen = detailAsync.asData?.value.isOpen ?? false;
    final isApproved = detailAsync.asData?.value.status == 'APPROVED';
    final editPath = '/stock-counts/new?companyId=$companyId&branchId=$branchId&stockcntId=$stockcntId';

    return AppPageScaffold(
      currentPath: '/stock-counts',
      eyebrow: 'Stock count',
      title: stockcntId,
      showBack: true,
      trailing: [
        if (isOpen)
          AppHeaderAction(
            icon: Icons.edit_outlined,
            label: 'Edit',
            onPressed: () => context.push(editPath),
          ),
      ],
      bottomBar: isOpen
          ? FilledButton(onPressed: () => context.push(editPath), child: const Text('Review & submit'))
          : isApproved
          ? FilledButton(onPressed: () => _updateStock(context, ref), child: const Text('Update stock'))
          : null,
      body: detailAsync.when(
        data: (stockCount) {
          final variance = stockCount.totalVarQty;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _StatusBanner(status: stockCount.status, isOpen: stockCount.isOpen),
              const SizedBox(height: 16),
              InfoSectionCard(
                title: 'Details',
                rows: [
                  ('Warehouse', stockCount.whseCode),
                  ('Last updated', stockCount.dateUpdated),
                  ('Total variance', variance.toStringAsFixed(1)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _Stat(label: 'Lines', value: '${stockCount.lines.length}')),
                  const SizedBox(width: 12),
                  Expanded(child: _Stat(label: 'Counted units', value: stockCount.totalCountQty.toStringAsFixed(0))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Stat(
                      label: 'Variance',
                      value: variance.toStringAsFixed(0),
                      color: variance == 0 ? t.text : t.warningFg,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SectionHeading('Lines', trailing: '${stockCount.lines.length}'),
              const SizedBox(height: 12),
              for (final line in stockCount.lines) _LineRow(line: line),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorView(
          message: error is ApiException ? error.message : 'An unexpected error occurred.',
          onRetry: () => ref.invalidate(stockCountDetailProvider(args)),
        ),
      ),
    );
  }
}

/// Prominent, color-coded banner surfacing the stock count's current status
/// — the edit flow only allows editing while OPEN, so this must be
/// unmistakable before the user attempts to edit.
class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.status, required this.isOpen});

  final String status;
  final bool isOpen;

  @override
  Widget build(BuildContext context) {
    return BannerCard(
      tone: stockCountStatusTone(status),
      icon: isOpen ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
      title: 'STATUS: $status',
      message: isOpen ? 'This count can still be edited.' : 'This count is locked and can no longer be edited.',
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color ?? t.text)),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 12, color: t.muted)),
        ],
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line});

  final StockCountLine line;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(line.productTitle, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(line.productCode, style: TextStyle(color: t.muted, fontSize: 12)),
                  if (line.compQty != null) ...[const SizedBox(height: 6), VarianceBadge(line: line)],
                ],
              ),
            ),
            Text('Qty: ${line.countQty}', style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
