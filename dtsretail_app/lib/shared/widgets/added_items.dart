import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../app/theme/app_theme.dart';
import 'app_components.dart';
import 'empty_results_view.dart';
import 'qty_stepper.dart';

/// One item of a stock document on a single row, quantity included. Swipe left
/// to remove. Shared by the stock pick and stock count forms.
class AddedItemCard extends StatelessWidget {
  const AddedItemCard({
    super.key,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.qty,
    required this.onQtyChanged,
    required this.onRemove,
    this.isLatest = false,
    this.detail,
  });

  /// Identifies the item in its list.
  final String id;
  final String title;
  final String subtitle;
  final double qty;
  final ValueChanged<double> onQtyChanged;
  final VoidCallback onRemove;

  /// Outlines the item that was added last.
  final bool isLatest;

  /// Extra line under the item.
  final Widget? detail;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      container: true,
      customSemanticsActions: {const CustomSemanticsAction(label: 'Remove'): onRemove},
      child: Dismissible(
        key: ValueKey('swipe_$id'),
        direction: DismissDirection.endToStart,
        background: const _RemoveBackground(),
        onDismissed: (_) => onRemove(),
        child: AppCard(
          selected: isLatest,
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(
                        children: [
                          if (isLatest)
                            TextSpan(
                              text: 'Just added · ',
                              style: TextStyle(color: t.primary, fontWeight: FontWeight.w700),
                            ),
                          TextSpan(text: subtitle),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.muted, fontSize: 12),
                    ),
                    if (detail != null) ...[const SizedBox(height: 2), detail!],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(width: 124, child: QtyStepper(qty: qty, onChanged: onQtyChanged, compact: true)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RemoveBackground extends StatelessWidget {
  const _RemoveBackground();

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, AppTone.danger);
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 20),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadii.card)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Remove', style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          Icon(Icons.delete_outline_rounded, color: fg),
        ],
      ),
    );
  }
}

/// Whether any of [texts] contains the search [text].
bool matchesItemSearch(String text, List<String> texts) {
  final search = text.trim().toLowerCase();
  return texts.any((value) => value.toLowerCase().contains(search));
}

/// Above the added items: the ways to add one, and a search inside the list.
class AddedItemsHeader extends StatelessWidget {
  const AddedItemsHeader({
    super.key,
    required this.onScanPressed,
    required this.onSearchPressed,
    required this.searchController,
    required this.onSearchChanged,
    required this.shownCount,
    required this.totalCount,
    this.filters,
  });

  final VoidCallback onScanPressed;
  final VoidCallback onSearchPressed;
  final TextEditingController searchController;

  /// Called on typing and on clearing.
  final VoidCallback onSearchChanged;
  final int shownCount;
  final int totalCount;

  /// More ways to narrow the list, under the search.
  final Widget? filters;

  @override
  Widget build(BuildContext context) {
    final search = searchController.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AddItemButtons(onScanPressed: onScanPressed, onSearchPressed: onSearchPressed),
        const SizedBox(height: 10),
        if (totalCount == 0)
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: EmptyResultsView(message: 'No items yet. Scan a barcode or search for a product to add one.'),
          )
        else ...[
          AppSearchField(
            fieldKey: const Key('filter_items'),
            controller: searchController,
            hint: 'Find in added items',
            onChanged: (_) => onSearchChanged(),
            onClear: search.isEmpty
                ? null
                : () {
                    searchController.clear();
                    onSearchChanged();
                  },
          ),
          if (filters != null) ...[const SizedBox(height: 4), filters!],
          const SizedBox(height: 8),
          Text(
            shownCount == 0
                ? (search.isEmpty ? 'No items here' : 'No added item matches "$search"')
                : shownCount < totalCount || search.isNotEmpty
                ? '$shownCount of $totalCount items'
                : 'New items go on top · swipe left to remove',
            style: TextStyle(color: context.tokens.muted, fontSize: 12),
          ),
        ],
      ],
    );
  }
}

/// The two ways to add an item: scan it or search for it.
class AddItemButtons extends StatelessWidget {
  const AddItemButtons({super.key, required this.onScanPressed, required this.onSearchPressed});

  final VoidCallback onScanPressed;
  final VoidCallback onSearchPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TintedButton(
            label: 'Scan barcode',
            icon: Icons.qr_code_scanner_rounded,
            height: 48,
            onPressed: onScanPressed,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TintedButton(
            label: 'Search product',
            icon: Icons.playlist_add_rounded,
            height: 48,
            onPressed: onSearchPressed,
          ),
        ),
      ],
    );
  }
}
