import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/panel_columns.dart';
import '../../authentication/presentation/providers/auth_providers.dart';
import '../data/receive_repository.dart';
import '../domain/receive_models.dart';
import '../domain/scan_matching.dart';
import 'new_product_dialog.dart';

/// What was read from the document, checked by the user before it fills any
/// quantity. Pops quantities keyed by order line.
class ScanReviewPage extends ConsumerStatefulWidget {
  const ScanReviewPage({super.key, required this.scanned, required this.orderLines});

  final List<ScannedLine> scanned;
  final List<PoLine> orderLines;

  @override
  ConsumerState<ScanReviewPage> createState() => _ScanReviewPageState();
}

class _ScanReviewPageState extends ConsumerState<ScanReviewPage> {
  late final List<ScanMatch> _matches = [for (final s in widget.scanned) matchScannedLine(s, widget.orderLines)];

  /// Sure matches start ticked; uncertain ones wait for the user.
  late final Set<int> _accepted = {
    for (final (i, m) in _matches.indexed)
      if (m.kind == MatchKind.sure) i,
  };

  /// Scanned rows turned into catalogue products, with their new codes.
  final Map<int, String> _created = {};

  Map<String, double> _quantities() {
    final result = <String, double>{};
    for (final i in _accepted) {
      final match = _matches[i];
      result.update(match.line!.key, (qty) => qty + match.scanned.quantity, ifAbsent: () => match.scanned.quantity);
    }
    return result;
  }

  Future<void> _addProduct(int index) async {
    final auth = ref.read(authStateProvider);
    if (auth is! AuthAuthenticated) return;
    final code = await showDialog<String>(
      context: context,
      builder: (_) => NewProductDialog(
        scanned: _matches[index].scanned,
        create: (product) => ref.read(receiveRepositoryProvider).createProduct({
          'companyId': auth.session.companyId,
          ...product,
        }, auth.session.loginId),
      ),
    );
    if (code != null && mounted) setState(() => _created[index] = code);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final quantities = _quantities();
    final over = widget.orderLines.where((l) => (quantities[l.key] ?? 0) > l.outstandingQty).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Check scanned items')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
        children: [
          Text(
            '${_matches.length} ${_matches.length == 1 ? 'line' : 'lines'} read. Nothing is saved until you receive.',
            style: TextStyle(color: t.muted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          if (over.isNotEmpty) ...[
            BannerCard(
              tone: AppTone.warning,
              icon: Icons.warning_amber_rounded,
              title:
                  'More than is due for ${over.map((l) => l.description).join(', ')}. Only the due quantity is filled in.',
            ),
            const SizedBox(height: 12),
          ],
          CardGrid(
            gap: 8,
            children: [
              for (final (i, match) in _matches.indexed)
                AppCard(
                  selected: _accepted.contains(i),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              match.line?.description ?? match.scanned.description,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          StatusPill(
                            label: switch (match.kind) {
                              MatchKind.sure => 'Matched',
                              MatchKind.check => 'Check',
                              MatchKind.none => _created.containsKey(i) ? 'Product added' : 'Not on order',
                            },
                            tone: switch (match.kind) {
                              MatchKind.sure => AppTone.success,
                              MatchKind.check => AppTone.warning,
                              MatchKind.none => AppTone.info,
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Read "${match.scanned.description}" · qty ${match.scanned.quantity.toStringAsFixed(0)}',
                        style: TextStyle(color: t.muted, fontSize: 12),
                      ),
                      if (match.line != null)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text('Use for ${match.line!.docNo}', style: const TextStyle(fontSize: 13)),
                          value: _accepted.contains(i),
                          onChanged: match.scanned.quantity <= 0
                              ? null
                              : (on) => setState(() => on == true ? _accepted.add(i) : _accepted.remove(i)),
                        )
                      else if (_created.containsKey(i))
                        Text(
                          'Code ${_created[i]}. Raise a purchase order to receive it.',
                          style: TextStyle(color: t.muted, fontSize: 12),
                        )
                      else
                        TextButton.icon(
                          onPressed: () => _addProduct(i),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add as product'),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: FilledButton(
            onPressed: _accepted.isEmpty ? null : () => Navigator.of(context).pop(quantities),
            child: Text('Use ${_accepted.length} ${_accepted.length == 1 ? 'line' : 'lines'}'),
          ),
        ),
      ),
    );
  }
}
