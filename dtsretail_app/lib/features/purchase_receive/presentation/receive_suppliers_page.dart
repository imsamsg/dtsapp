import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/app_page_scaffold.dart';
import '../../../shared/widgets/empty_results_view.dart';
import '../../../shared/widgets/grouped_list.dart';
import '../../../shared/widgets/record_row.dart';
import '../../authentication/presentation/providers/auth_providers.dart';
import '../../pos_shift/presentation/shift_format.dart';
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

    return AppPageScaffold(
      currentPath: '/receive',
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
            child: GroupedListView(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
              header: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppSearchField(hint: 'Search supplier', onChanged: (v) => setState(() => _search = v)),
              ),
              itemCount: list.length,
              itemBuilder: (context, index, place) {
                final s = list[index];
                return RecordRow(
                  title: s.name,
                  subtitle: '${s.poCount} open ${s.poCount == 1 ? 'order' : 'orders'}',
                  value: '${formatQuantity(s.pendingQty)} due',
                  place: place,
                  onTap: () => context.push('/receive/${Uri.encodeComponent(s.code)}'),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
