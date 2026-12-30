import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/product/domain/entities/product.dart';
import '../../features/product/presentation/providers/product_providers.dart';
import 'voice_command.dart';
import 'voice_match.dart';

/// Validity is checked after every confirmation, network lookup, or chooser.
typedef VoiceGuard = bool Function();
typedef VoiceHandler = Future<String> Function(VoiceCommand command, VoiceGuard valid);

class VoiceContextRegistry {
  final _entries = <Object, (bool Function(), VoiceHandler)>{};
  void register(Object owner, bool Function() current, VoiceHandler handler) {
    _entries[owner] = (current, handler);
  }
  void unregister(Object owner) => _entries.remove(owner);
  VoiceHandler? get active {
    for (final entry in _entries.values.toList().reversed) {
      if (entry.$1()) return entry.$2;
    }
    return null;
  }
}

final voiceContextRegistryProvider = Provider((ref) => VoiceContextRegistry());

/// Register only the visible route, with the latest handlers. Covered or
/// disposed document pages cannot receive commands from another screen.
class VoiceContextScope extends ConsumerStatefulWidget {
  const VoiceContextScope({super.key, required this.handler, required this.child});
  final VoiceHandler handler;
  final Widget child;
  @override
  ConsumerState<VoiceContextScope> createState() => _VoiceContextScopeState();
}
class _VoiceContextScopeState extends ConsumerState<VoiceContextScope> {
  late final VoiceContextRegistry _registry;
  @override
  void initState() {
    super.initState();
    _registry = ref.read(voiceContextRegistryProvider);
    _registry.register(this, () => mounted && (ModalRoute.of(context)?.isCurrent ?? false),
        (command, valid) => widget.handler(command,
            () => mounted && (ModalRoute.of(context)?.isCurrent ?? false) && valid()));
  }
  @override
  void dispose() {
    _registry.unregister(this);
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => widget.child;
}

Future<bool> confirmVoiceAction(BuildContext context, String title, String details) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AlertDialog(
        title: Text(title), content: Text(details),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Confirm')),
        ],
      ),
    ) == true;

/// Multiple matches are always offered in relevance order, never silently
/// selected. Also confirm the sole candidate when it is not an exact match.
Future<T?> chooseVoiceMatch<T>(BuildContext context, List<T> ranked, String query,
    {required String Function(T) title, required String Function(T) code,
    required String Function(T) barcode, String Function(T)? subtitle,
    bool forceChoice = false}) async {
  if (ranked.isEmpty) return null;
  final top = ranked.first;
  if (!forceChoice && ranked.length == 1 &&
      voiceMatchScore(query, title(top), code(top), barcode(top)) >= 900) return top;
  return showModalBottomSheet<T>(
    context: context, isScrollControlled: true, useSafeArea: true,
    builder: (sheet) => SizedBox(
      height: MediaQuery.sizeOf(sheet).height * .55,
      child: Column(children: [
        const Padding(padding: EdgeInsets.all(16), child: Text('Select matching item', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600))),
        Expanded(child: ListView.separated(
          itemCount: ranked.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (_, i) => ListTile(
            title: Text(title(ranked[i])),
            subtitle: Text('${code(ranked[i])}${subtitle == null ? '' : ' · ${subtitle(ranked[i])}'}${i == 0 ? ' · Best match' : ''}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pop(sheet, ranked[i]),
          ),
        )),
        TextButton(onPressed: () => Navigator.pop(sheet), child: const Text('Cancel')),
      ]),
    ),
  );
}

Future<List<Product>> voiceProducts(WidgetRef ref, String company, String query) async {
  final search = ref.read(searchProductsUsecaseProvider);
  final candidates = <(String, String), Product>{};
  Future<void> collect(String term) async {
    final result = await search(companyId: company, searchString: term, size: 50);
    for (final p in result.items.where((p) => p.companyId == company)) {
      candidates[(p.productTypeCode, p.productCode)] = p;
    }
  }

  List<Product> rank() => rankVoiceMatches(candidates.values, query,
      title: (p) => p.productTitle, code: (p) => p.productCode, barcode: (p) => p.productBarcode);
  await collect(query);
  final initial = rank();
  if (initial.isNotEmpty) return initial;
  // The server may require a literal substring. Only broaden an unsuccessful
  // search, using up to two meaningful words rather than fetching the catalog.
  final terms = query.toLowerCase().split(RegExp(r'[^a-z0-9]+'))
      .where((word) => word.length >= 4 && word != query.toLowerCase() &&
          !const {'item', 'product', 'please', 'with'}.contains(word)).toSet().toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final term in terms.take(2)) {
    try {
      await collect(term);
    } catch (_) {
      // Keep any results already retrieved if a fallback request fails.
    }
  }
  return rank();
}

Future<Product?> chooseVoiceProduct(BuildContext context, List<Product> products, String query) =>
    chooseVoiceMatch(context, products, query, title: (p) => p.productTitle,
        code: (p) => p.productCode, barcode: (p) => p.productBarcode,
        subtitle: (p) => 'On hand: ${p.qtyOnHand}');

/// Shared draft-line operations. Each adapter invokes the existing page's
/// mutations, and only the page can decide if it is editable. [remove] records
/// its own undo, so that a removal by hand counts as the latest change too.
Future<String> handleVoiceLines<T>({
  required BuildContext context, required WidgetRef ref, required VoiceCommand command,
  required VoiceGuard valid, required String companyId, required List<T> Function() lines,
  required String Function(T) title, required String Function(T) code,
  required String Function(T) barcode, required String Function(T) identity,
  required double Function(T) quantity, required void Function(T, double) changeQty,
  required void Function(T) remove, void Function(Product, double)? add,
  void Function(VoidCallback)? rememberUndo,
  String? Function(T, double)? validateQty,
}) async {
  if (!valid()) return 'This document is not available.';
  if (command.intent == VoiceIntent.add && add != null) {
    final matches = await voiceProducts(ref, companyId, command.target);
    if (!valid() || !context.mounted) return 'Command cancelled.';
    final active = matches.where((p) => p.status == ProductStatus.active).toList();
    if (active.isEmpty) return 'No active product found. Please speak again.';
    final product = await chooseVoiceProduct(context, active, command.target);
    if (product == null || !valid()) return 'Item not added.';
    final previous = {for (final line in lines()) identity(line): quantity(line)};
    add(product, command.value!);
    for (final line in lines()) {
      final id = identity(line), added = quantity(line), old = previous[id];
      if (old == added) continue;
      rememberUndo?.call(() {
        for (final latest in lines().toList()) {
          if (identity(latest) != id || quantity(latest) != added) continue;
          old == null ? remove(latest) : changeQty(latest, old);
          return;
        }
      });
      break;
    }
    return '${product.productTitle}, quantity ${command.value}, added.';
  }
  if (!const {VoiceIntent.setQty, VoiceIntent.increaseQty, VoiceIntent.decreaseQty, VoiceIntent.remove}.contains(command.intent)) {
    return 'This action is not available on this screen.';
  }
  final matches = rankVoiceMatches(lines(), command.target, title: title, code: code, barcode: barcode);
  if (matches.isEmpty) return 'Item not found in this document. Please speak again.';
  final selected = await chooseVoiceMatch(context, matches, command.target,
      title: title, code: code, barcode: barcode, subtitle: (line) => 'Qty ${quantity(line)}');
  if (selected == null || !valid() || !context.mounted) return 'Command cancelled.';
  T? current() {
    for (final line in lines()) {
      if (identity(line) == identity(selected)) return line;
    }
    return null;
  }
  final line = current();
  if (line == null) return 'That item is no longer in the document.';
  final before = quantity(line);
  if (command.intent == VoiceIntent.remove) {
    if (!await confirmVoiceAction(context, 'Remove ${title(line)}?', 'Quantity: $before') || !valid()) {
      return 'Removal cancelled.';
    }
    final latest = current();
    if (latest == null || quantity(latest) != before) return 'Item changed. Please try again.';
    remove(latest);
    return '${title(line)} removed.';
  }
  final newQty = switch (command.intent) {
    VoiceIntent.increaseQty => before + command.value!,
    VoiceIntent.decreaseQty => before - command.value!,
    _ => command.value!,
  };
  if (!newQty.isFinite || newQty < 0 || newQty > 1000000000) return 'Invalid quantity. Please speak again.';
  final error = validateQty?.call(line, newQty);
  if (error != null) return error;
  changeQty(line, newQty);
  rememberUndo?.call(() {
    final latest = current();
    if (latest != null && quantity(latest) == newQty) changeQty(latest, before);
  });
  return '${title(line)} quantity changed to $newQty.';
}
