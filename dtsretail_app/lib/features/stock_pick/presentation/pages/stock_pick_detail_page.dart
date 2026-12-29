import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/voice/voice_command.dart';
import '../../../../core/voice/voice_context.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../../shared/widgets/totals_panel.dart';
import '../../../pos_shift/presentation/shift_format.dart';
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
    final pick = detailAsync.asData?.value;
    final isOpen = pick?.isOpen ?? false;

    return VoiceContextScope(
      handler: (command, valid) async {
        final auth = ref.read(authStateProvider);
        bool allowed() {
          if (!context.mounted || !valid() || auth is! AuthAuthenticated) return false;
          final current = ref.read(authStateProvider);
          return current is AuthAuthenticated &&
              current.session.loginId == auth.session.loginId &&
              current.session.companyId == companyId && current.session.branchId == branchId;
        }
        if (command.intent != VoiceIntent.deleteDocument || !isOpen || !allowed()) {
          return 'That action is not available for this stock pick.';
        }
        await _confirmDelete(context, ref, voiceGuard: allowed);
        return 'Delete request finished. Check the document status.';
      },
      child: AppPageScaffold(
      currentPath: '/stock-picks',
      title: stockPickId,
      subtitle: pick == null ? 'Stock pick' : '${pick.whseCode} · Updated ${formatStamp(pick.dateUpdated)}',
      status: pick == null ? null : StockPickStatusChip(status: pick.status),
      showBack: true,
      trailing: [
        if (isOpen)
          AppHeaderAction(
            icon: Icons.delete_outline,
            label: 'Delete',
            onPressed: () => _confirmDelete(context, ref),
          ),
      ],
      bottomBar: isOpen
          ? BottomActions(
              children: [
                FilledButton(
                  onPressed: () => context.push(
                    '/stock-picks/new?companyId=$companyId&branchId=$branchId&stockPickId=$stockPickId',
                  ),
                  child: const Text('Continue pick'),
                ),
              ],
            )
          : null,
      body: detailAsync.when(
        data: (stockPick) => GroupedListView(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TotalsPanel(
                totals: [
                  (key: null, label: 'Items', value: '${stockPick.lines.length}', icon: Icons.format_list_bulleted_rounded),
                  (key: null, label: 'Quantity', value: formatQuantity(stockPick.totalQty), icon: Icons.inventory_2_outlined),
                  (key: null, label: 'Value', value: formatMoney(stockPick.totalNettPrice), icon: Icons.payments_outlined),
                ],
              ),
              if (!stockPick.isOpen) ...[
                const SizedBox(height: 8),
                const BannerCard(
                  tone: AppTone.neutral,
                  icon: Icons.lock_outline_rounded,
                  title: 'This pick is locked and can no longer be edited.',
                ),
              ],
              const SizedBox(height: 14),
              SectionHeading('Items', trailing: '${stockPick.lines.length}'),
              const SizedBox(height: 8),
            ],
          ),
          itemCount: stockPick.lines.length,
          itemBuilder: (_, index, place) => _LineRow(line: stockPick.lines[index], place: place),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorView(
          message: error is ApiException ? error.message : 'An unexpected error occurred.',
          onRetry: () => ref.invalidate(stockPickDetailProvider(args)),
        ),
      ),
    ));
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, {VoiceGuard? voiceGuard}) async {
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
    if (confirmed != true || !context.mounted || (voiceGuard != null && !voiceGuard())) return;

    try {
      if (voiceGuard != null) {
        final current = await ref.read(getStockPickDetailUsecaseProvider)(companyId: companyId, branchId: branchId, stockPickId: stockPickId);
        if (!current.isOpen || !voiceGuard()) return;
      }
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

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line, required this.place});

  final StockPickLine line;
  final RowPlace place;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: context.tokens.muted, fontSize: 12);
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
                Text(line.productCode, style: muted),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text('Qty ${formatQuantity(line.qty)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
