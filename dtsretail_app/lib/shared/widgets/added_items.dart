import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../app/theme/app_theme.dart';
import 'app_components.dart';
import 'grouped_list.dart';
import 'qty_stepper.dart';

/// A column of the items table on a bigger screen.
typedef ItemColumn = ({String label, double width, bool end});

/// Something to do with one item, listed when it is tapped.
typedef ItemOption = ({IconData icon, String label, VoidCallback onTap});

const _qtyWidth = 148.0;
const _optionsWidth = 48.0;

/// One item of a stock document, quantity included. Swipe left to remove, or
/// tap for the options. Shared by the count, pick and receive forms.
class AddedItemRow extends StatelessWidget {
  const AddedItemRow({
    super.key,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.qty,
    required this.onQtyChanged,
    required this.onRemove,
    required this.place,
    this.isLatest = false,
    this.detail,
    this.leading,
    this.options = const [],
    this.columns = const [],
    this.columnsAfterQty = const [],
  });

  /// Identifies the item in its list.
  final String id;
  final String title;
  final String subtitle;
  final double qty;
  final ValueChanged<double> onQtyChanged;
  final VoidCallback onRemove;
  final RowPlace place;

  /// Tints the item that was added last.
  final bool isLatest;

  /// Extra line under the item, where there is no room for columns. It runs
  /// the full width of the row, under [leading] and the quantity too.
  final Widget? detail;

  /// Before the title, such as the product's picture.
  final Widget? leading;

  /// Shown above "Remove item".
  final List<ItemOption> options;

  /// In place of [subtitle] and [detail] when there is room for a table.
  final List<(ItemColumn, Widget)> columns;
  final List<(ItemColumn, Widget)> columnsAfterQty;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    void openOptions() => _showOptions(context);
    final stepper = QtyStepper(qty: qty, onChanged: onQtyChanged, onTint: isLatest);
    return Semantics(
      container: true,
      customSemanticsActions: {const CustomSemanticsAction(label: 'Remove'): onRemove},
      child: Dismissible(
        key: ValueKey('swipe_$id'),
        direction: DismissDirection.endToStart,
        background: const _RemoveBackground(),
        onDismissed: (_) => onRemove(),
        child: GroupedRow(
          first: place.first,
          last: place.last,
          color: isLatest ? t.tint : null,
          padding: EdgeInsets.fromLTRB(12, context.rowGap, 8, context.rowGap),
          onTap: openOptions,
          child: place.wide
              ? Row(
                  children: [
                    if (leading != null) ...[leading!, const SizedBox(width: 10)],
                    Expanded(child: _title()),
                    for (final (column, cell) in columns) RowCell(width: column.width, end: column.end, child: cell),
                    RowCell(width: _qtyWidth, end: true, child: stepper),
                    for (final (column, cell) in columnsAfterQty)
                      RowCell(width: column.width, end: column.end, child: cell),
                    SizedBox(
                      width: _optionsWidth,
                      child: IconButton(
                        tooltip: 'Item options',
                        icon: Icon(Icons.more_vert_rounded, size: 20, color: t.muted),
                        onPressed: openOptions,
                      ),
                    ),
                  ],
                )
              : leading == null
              ? Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _title(),
                          const SizedBox(height: 2),
                          _subtitle(t),
                          if (detail != null) ...[const SizedBox(height: 2), detail!],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    stepper,
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        leading!,
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [_title(), const SizedBox(height: 2), _subtitle(t)],
                          ),
                        ),
                        const SizedBox(width: 8),
                        stepper,
                      ],
                    ),
                    if (detail != null) ...[const SizedBox(height: 6), detail!],
                  ],
                ),
        ),
      ),
    );
  }

  Widget _title() => Text(
    title,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w700),
  );

  Widget _subtitle(AppTokens t) => Text.rich(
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
  );

  Future<void> _showOptions(BuildContext context) {
    final all = [...options, (icon: Icons.delete_outline_rounded, label: 'Remove item', onTap: onRemove)];
    return showModalBottomSheet<void>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
              child: Text(title, style: Theme.of(sheet).textTheme.titleMedium),
            ),
            for (final option in all)
              ListTile(
                leading: Icon(option.icon, color: sheet.tokens.primary),
                title: Text(option.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.of(sheet).pop();
                  option.onTap();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

/// Column names above a table of [AddedItemRow]s.
class AddedItemsHeading extends StatelessWidget {
  const AddedItemsHeading({
    super.key,
    required this.qtyLabel,
    this.columns = const [],
    this.columnsAfterQty = const [],
  });

  final String qtyLabel;
  final List<ItemColumn> columns;
  final List<ItemColumn> columnsAfterQty;

  @override
  Widget build(BuildContext context) {
    Widget cell(ItemColumn column) => RowCell(width: column.width, end: column.end, child: Text(column.label));
    return Padding(
      // A row has less room at its right edge, for the options button.
      padding: const EdgeInsets.only(right: _optionsWidth - 4),
      child: Row(
        children: [
          const Expanded(child: Text('Product')),
          for (final column in columns) cell(column),
          RowCell(width: _qtyWidth, end: true, child: Text(qtyLabel)),
          for (final column in columnsAfterQty) cell(column),
        ],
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
      color: bg,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Remove',
            style: TextStyle(color: fg, fontWeight: FontWeight.w700),
          ),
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

/// Whether [text] is a barcode, typed or sent by a hardware scanner, rather
/// than words to look for. [known] are the barcodes already on the document.
bool isBarcode(String text, Iterable<String> known) =>
    RegExp(r'^\d{7,}[\dXx]$').hasMatch(text) || (text.isNotEmpty && known.contains(text));

/// Above the added items: one box that finds an added item or a new product,
/// and the scan button.
class AddedItemsHeader extends StatelessWidget {
  const AddedItemsHeader({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
    required this.onScan,
    required this.onFindProducts,
    required this.shownCount,
    required this.totalCount,
    this.hint = 'Find or add a product',
    this.findLabel = 'Search all products',
    this.emptyMessage = 'No items yet. Scan a barcode or search for a product to add one.',
    this.filters,
    this.actions,
  });

  final TextEditingController controller;

  /// Called on typing and on clearing.
  final VoidCallback onChanged;

  /// Enter, or the end of a hardware scan.
  final ValueChanged<String> onSubmitted;
  final VoidCallback onScan;

  /// Looks for the typed words beyond the added items.
  final VoidCallback onFindProducts;
  final int shownCount;
  final int totalCount;
  final String hint;
  final String findLabel;
  final String emptyMessage;

  /// Narrows the list. Beside the search when there is room.
  final Widget? filters;

  /// More ways to add items.
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final search = controller.text.trim();
    final searchRow = Row(
      children: [
        Expanded(
          child: AppSearchField(
            fieldKey: const Key('filter_items'),
            controller: controller,
            hint: hint,
            onChanged: (_) => onChanged(),
            onSubmitted: onSubmitted,
            onClear: search.isEmpty
                ? null
                : () {
                    controller.clear();
                    onChanged();
                  },
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 98,
          child: TintedButton(label: 'Scan', icon: Icons.qr_code_scanner_rounded, onPressed: onScan),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= GroupedListView.tableWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide && filters != null && totalCount > 0)
              Row(
                children: [
                  Expanded(child: searchRow),
                  const SizedBox(width: 12),
                  SizedBox(width: 360, child: filters),
                ],
              )
            else ...[
              searchRow,
              if (filters != null && totalCount > 0) ...[const SizedBox(height: 8), filters!],
            ],
            if (actions != null) ...[const SizedBox(height: 8), actions!],
            const SizedBox(height: 8),
            if (search.isNotEmpty) ...[
              GroupedRow(
                onTap: onFindProducts,
                child: Row(
                  children: [
                    Icon(Icons.playlist_add_rounded, size: 22, color: t.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '$findLabel for "$search"',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.primary, fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (totalCount == 0 && search.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                child: Text(
                  emptyMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.muted, fontSize: 14, height: 1.5),
                ),
              )
            else if (totalCount > 0 && shownCount < totalCount)
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
                child: Text(
                  shownCount > 0
                      ? '$shownCount of $totalCount items'
                      : search.isEmpty
                      ? 'No items here'
                      : 'No added item matches "$search"',
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Under the added items.
class AddedItemsHint extends StatelessWidget {
  const AddedItemsHint({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
    child: Text(
      'Swipe left to remove, or tap an item for options',
      style: TextStyle(color: context.tokens.muted, fontSize: 12),
    ),
  );
}
