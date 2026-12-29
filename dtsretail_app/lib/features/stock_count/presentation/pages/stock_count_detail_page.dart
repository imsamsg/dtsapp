import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/voice/voice_command.dart';
import '../../../../core/voice/voice_context.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../../shared/widgets/totals_panel.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../pos_shift/presentation/shift_format.dart';
import '../../domain/entities/stock_count.dart';
import '../../domain/entities/stock_count_line.dart';
import '../providers/stock_count_providers.dart';
import '../widgets/stock_count_status_chip.dart';
import '../widgets/variance_badge.dart';

class StockCountDetailPage extends ConsumerWidget {
  const StockCountDetailPage({super.key, required this.companyId, required this.branchId, required this.stockcntId});

  final String companyId;
  final String branchId;
  final String stockcntId;

  Future<void> _updateStock(BuildContext context, WidgetRef ref, {VoiceGuard? voiceGuard}) async {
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
    if (confirmed != true || !context.mounted || (voiceGuard != null && !voiceGuard())) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (voiceGuard != null) {
        final current = await ref.read(getStockCountDetailUsecaseProvider)(companyId: companyId, branchId: branchId, stockcntId: stockcntId);
        if (current.status != 'APPROVED' || !voiceGuard()) return;
      }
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
    final args = (companyId: companyId, branchId: branchId, stockcntId: stockcntId);
    final detailAsync = ref.watch(stockCountDetailProvider(args));
    final count = detailAsync.asData?.value;
    final editPath = '/stock-counts/new?companyId=$companyId&branchId=$branchId&stockcntId=$stockcntId';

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
        if (command.intent != VoiceIntent.updateStock || count?.status != 'APPROVED' || !allowed()) {
          return 'That action is not available for this stock count.';
        }
        await _updateStock(context, ref, voiceGuard: allowed);
        return 'Stock update request finished. Check the document status.';
      },
      child: AppPageScaffold(
      currentPath: '/stock-counts',
      title: stockcntId,
      subtitle: count == null ? 'Stock count' : '${count.whseCode} · Updated ${formatStamp(count.dateUpdated)}',
      status: count == null ? null : StockCountStatusChip(status: count.status),
      showBack: true,
      bottomBar: switch (count) {
        StockCount(isOpen: true) => BottomActions(
          children: [
            FilledButton(onPressed: () => context.push(editPath), child: const Text('Continue count')),
          ],
        ),
        StockCount(status: 'APPROVED') => BottomActions(
          children: [
            FilledButton(onPressed: () => _updateStock(context, ref), child: const Text('Update stock')),
          ],
        ),
        _ => null,
      },
      body: detailAsync.when(
        data: (count) => GroupedListView(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
          header: _Summary(count: count),
          heading: _LineRow.heading,
          itemCount: count.lines.length,
          itemBuilder: (_, index, place) => _LineRow(line: count.lines[index], place: place),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorView(
          message: error is ApiException ? error.message : 'An unexpected error occurred.',
          onRetry: () => ref.invalidate(stockCountDetailProvider(args)),
        ),
      ),
    ));
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.count});

  final StockCount count;

  @override
  Widget build(BuildContext context) {
    double units(Variance variance) => count.lines
        .where((line) => varianceOf(line) == variance)
        .fold(0, (sum, line) => sum + line.variance!.abs());
    final toCheck = count.lines
        .where((line) => const [Variance.short, Variance.excess].contains(varianceOf(line)))
        .length;
    final short = units(Variance.short);
    final excess = units(Variance.excess);
    // The lines are what the user sees, so the totals add up from them. A
    // count saved without system quantities only has the server's figure.
    final net = count.lines.every((line) => line.variance != null) ? excess - short : count.totalVarQty;
    final counted = count.lines.fold<double>(0, (sum, line) => sum + line.countQty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TotalsPanel(
          totals: [
            (key: null, label: 'Items', value: '${count.lines.length}', icon: Icons.format_list_bulleted_rounded),
            (key: null, label: 'Counted', value: formatQty(counted), icon: Icons.fact_check_outlined),
            (key: null, label: 'To check', value: '$toCheck', icon: Icons.report_problem_outlined),
            (key: null, label: 'Net units', value: formatSignedQty(net), icon: Icons.compare_arrows_rounded),
          ],
        ),
        if (toCheck > 0) ...[
          const SizedBox(height: 8),
          BannerCard(
            tone: AppTone.danger,
            icon: Icons.warning_amber_rounded,
            title: toCheck == 1 ? '1 product does not match' : '$toCheck products do not match',
            message: short > 0 && excess > 0
                ? 'Short ${formatQty(short)} and excess ${formatQty(excess)}, so the net is ${formatSignedQty(net)}.'
                : short > 0
                ? 'Short ${formatQty(short)}.'
                : 'Excess ${formatQty(excess)}.',
          ),
        ],
        if (!count.isOpen && count.status != 'APPROVED') ...[
          const SizedBox(height: 8),
          const BannerCard(
            tone: AppTone.neutral,
            icon: Icons.lock_outline_rounded,
            title: 'This count is locked and can no longer be edited.',
          ),
        ],
        const SizedBox(height: 14),
        SectionHeading('Items', trailing: '${count.lines.length}'),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line, required this.place});

  final StockCountLine line;
  final RowPlace place;

  static const heading = Row(
    children: [
      Expanded(child: Text('Product')),
      RowCell(width: 150, child: Text('Code')),
      RowCell(width: 90, end: true, child: Text('System')),
      RowCell(width: 90, end: true, child: Text('Counted')),
      RowCell(width: 110, end: true, child: Text('Difference')),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: context.tokens.muted, fontSize: 12);
    final title = Text(
      line.productTitle.isEmpty ? line.productCode : line.productTitle,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w700),
    );
    final counted = Text(
      formatQty(line.countQty),
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    );
    return GroupedRow(
      first: place.first,
      last: place.last,
      child: place.wide
          ? Row(
              children: [
                Expanded(child: title),
                RowCell(
                  width: 150,
                  child: Text(line.productCode, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
                ),
                RowCell(
                  width: 90,
                  end: true,
                  child: Text(line.compQty == null ? '–' : formatQty(line.compQty!), style: muted),
                ),
                RowCell(width: 90, end: true, child: counted),
                RowCell(width: 110, end: true, child: VarianceLabel(line: line, pill: true)),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      title,
                      const SizedBox(height: 2),
                      Text(
                        line.compQty == null
                            ? line.productCode
                            : '${line.productCode} · System ${formatQty(line.compQty!)}',
                        style: muted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    counted,
                    if (line.compQty != null) ...[const SizedBox(height: 2), VarianceLabel(line: line, pill: true)],
                  ],
                ),
              ],
            ),
    );
  }
}
