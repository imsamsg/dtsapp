import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/app_page_scaffold.dart';
import '../../../shared/widgets/empty_results_view.dart';
import '../../../shared/widgets/panel_columns.dart';
import '../../authentication/presentation/providers/auth_providers.dart';
import '../data/receive_repository.dart';

/// Suppliers with goods still to arrive.
class ReceiveSuppliersPage extends ConsumerStatefulWidget {
  const ReceiveSuppliersPage({super.key});

  @override
  ConsumerState<ReceiveSuppliersPage> createState() => _ReceiveSuppliersPageState();
}

class _ReceiveSuppliersPageState extends ConsumerState<ReceiveSuppliersPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    final branch = (companyId: auth.session.companyId, branchId: auth.session.branchId);
    final suppliers = ref.watch(suppliersToReceiveProvider(branch));
    final t = context.tokens;

    return AppPageScaffold(
      currentPath: '/receive',
      eyebrow: 'Purchasing',
      title: 'Receive stock',
      body: suppliers.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorView(
          message: '$error',
          onRetry: () => ref.invalidate(suppliersToReceiveProvider(branch)),
        ),
        data: (all) {
          if (all.isEmpty) {
            return const EmptyResultsView(
              icon: Icons.move_to_inbox_outlined,
              message: 'No approved purchase orders are waiting for goods.',
            );
          }
          final list = all.where((s) => '${s.name} ${s.code}'.toLowerCase().contains(_search.toLowerCase())).toList();
          return RefreshIndicator(
            onRefresh: () => ref.refresh(suppliersToReceiveProvider(branch).future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                AppSearchField(hint: 'Search supplier', onChanged: (v) => setState(() => _search = v)),
                const SizedBox(height: 12),
                CardGrid(
                  gap: 10,
                  children: [
                    for (final s in list)
                      AppCard(
                        onTap: () => context.push('/receive/${Uri.encodeComponent(s.code)}'),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                  Text('${s.poCount} open order(s)', style: TextStyle(color: t.muted, fontSize: 12)),
                                ],
                              ),
                            ),
                            StatusPill(label: '${s.pendingQty} due', tone: AppTone.info),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
