import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/app_page_scaffold.dart';
import '../../../shared/widgets/empty_results_view.dart';
import '../../../shared/widgets/grouped_list.dart';
import '../../../shared/widgets/record_row.dart';
import '../../authentication/presentation/providers/auth_providers.dart';
import '../../pos_shift/presentation/shift_format.dart';
import '../data/receive_repository.dart';
import '../domain/scanned_invoice.dart';
import 'document_photo.dart';

/// Suppliers with goods still to arrive.
class ReceiveSuppliersPage extends ConsumerStatefulWidget {
  const ReceiveSuppliersPage({super.key});

  @override
  ConsumerState<ReceiveSuppliersPage> createState() => _ReceiveSuppliersPageState();
}

class _ReceiveSuppliersPageState extends ConsumerState<ReceiveSuppliersPage> {
  String _search = '';
  bool _reading = false;

  void _tell(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  /// Reads a supplier invoice, finds its supplier from the name printed on
  /// it, and opens the receipt with the invoice filled in.
  Future<void> _scanInvoice(String companyId, List<SupplierBacklog> suppliers) async {
    final DocumentPhoto? photo;
    try {
      photo = await ref.read(documentPhotoProvider)(context);
    } catch (error) {
      if (mounted) _tell('Could not get a photo: $error');
      return;
    }
    if (photo == null || !mounted) return;
    if (photo.bytes.length > 10 * 1024 * 1024) return _tell('That photo is too large. Take it again closer to the page.');
    setState(() => _reading = true);
    ScannedInvoice scanned;
    try {
      scanned = await ref.read(receiveRepositoryProvider).scanInvoice(companyId, photo.bytes, photo.name);
    } catch (error) {
      if (mounted) _tell('Could not read the invoice: $error');
      return;
    } finally {
      if (mounted) setState(() => _reading = false);
    }
    if (!mounted) return;
    if (scanned.lines.isEmpty) return _tell('No item lines were found. Retake the photo flat and in good light.');
    final code = scanned.supplier?.suppCode ??
        await showModalBottomSheet<String>(
          context: context,
          isScrollControlled: true,
          builder: (_) => _SupplierChoiceSheet(scanned: scanned, suppliers: suppliers),
        );
    if (code == null || !mounted) return;
    context.push('/receive/${Uri.encodeComponent(code)}', extra: scanned);
  }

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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSearchField(hint: 'Search supplier', onChanged: (v) => setState(() => _search = v)),
                    const SizedBox(height: 8),
                    _reading
                        ? const Padding(
                            padding: EdgeInsets.all(8),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        : TintedButton(
                            key: const Key('scan_invoice'),
                            label: 'Scan supplier invoice',
                            icon: Icons.document_scanner_outlined,
                            height: 44,
                            onPressed: () => _scanInvoice(branch.companyId, all),
                          ),
                  ],
                ),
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

/// Asks which supplier a scanned invoice is from, when the name on it did not
/// clearly match one. The closest names come first.
class _SupplierChoiceSheet extends StatelessWidget {
  const _SupplierChoiceSheet({required this.scanned, required this.suppliers});

  final ScannedInvoice scanned;
  final List<SupplierBacklog> suppliers;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final likely = scanned.supplierChoices;
    final likelyCodes = {for (final c in likely) c.suppCode};
    final others = [for (final s in suppliers) if (!likelyCodes.contains(s.code)) s];
    Widget row(String code, String name, String subtitle) => ListTile(
      title: Text(name),
      subtitle: Text(subtitle, style: TextStyle(color: t.muted, fontSize: 12)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => Navigator.of(context).pop(code),
    );
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Which supplier is this from?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    scanned.vendorName.isEmpty
                        ? 'No supplier name was read from the invoice.'
                        : 'The invoice says "${scanned.vendorName}".',
                    style: TextStyle(color: t.muted),
                  ),
                ],
              ),
            ),
            if (likely.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: SectionHeading('Closest names')),
              for (final c in likely) row(c.suppCode, c.name, c.suppCode),
            ],
            if (others.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: SectionHeading('Suppliers with open orders')),
              for (final s in others) row(s.code, s.name, '${s.poCount} open ${s.poCount == 1 ? 'order' : 'orders'}'),
            ],
          ],
        ),
      ),
    );
  }
}
