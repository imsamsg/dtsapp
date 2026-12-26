import 'package:flutter/material.dart';

/// Panels in one column on a phone and in two on a bigger screen.
class PanelColumns extends StatelessWidget {
  const PanelColumns({super.key, required this.left, required this.right, this.single, this.gap = 12});

  final List<Widget> left;
  final List<Widget> right;

  /// Order on a phone, when it is not simply [left] followed by [right].
  final List<Widget>? single;
  final double gap;

  static const twoColumnWidth = 640.0;
  static const columnGap = 16.0;

  static bool fitsTwo(BoxConstraints constraints) => constraints.maxWidth >= twoColumnWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!fitsTwo(constraints)) return _column(single ?? [...left, ...right]);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _column(left)),
            const SizedBox(width: columnGap),
            Expanded(child: _column(right)),
          ],
        );
      },
    );
  }

  Widget _column(List<Widget> panels) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, panel) in panels.indexed) ...[if (index > 0) SizedBox(height: gap), panel],
    ],
  );
}

/// A short run of cards, side by side in pairs on a bigger screen. For a long
/// or growing list use [CardListView], which builds only what is on screen.
class CardGrid extends StatelessWidget {
  const CardGrid({super.key, required this.children, this.gap = 12});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = PanelColumns.fitsTwo(constraints) ? 2 : 1;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i += columns) ...[
              if (i > 0) SizedBox(height: gap),
              if (columns == 1)
                children[i]
              else
                _CardPair(children[i], i + 1 < children.length ? children[i + 1] : null),
            ],
          ],
        );
      },
    );
  }
}

/// A scrolling list of cards, in pairs on a bigger screen.
class CardListView extends StatelessWidget {
  const CardListView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.header,
    this.footer,
    this.controller,
    this.physics = const AlwaysScrollableScrollPhysics(),
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.manual,
    this.padding = const EdgeInsets.fromLTRB(20, 4, 20, 24),
    this.gap = 12,
    this.equalHeight = true,
  });

  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final Widget? header;
  final Widget? footer;
  final ScrollController? controller;
  final ScrollPhysics physics;
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;
  final EdgeInsets padding;
  final double gap;

  /// Off for cards that open and close, so one does not stretch its neighbour.
  final bool equalHeight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = PanelColumns.fitsTwo(constraints.deflate(padding)) ? 2 : 1;
        final rows = (itemCount / columns).ceil();
        final first = header == null ? 0 : 1;
        return ListView.separated(
          controller: controller,
          physics: physics,
          keyboardDismissBehavior: keyboardDismissBehavior,
          padding: padding,
          itemCount: first + rows + (footer == null ? 0 : 1),
          separatorBuilder: (_, _) => SizedBox(height: gap),
          itemBuilder: (context, index) {
            if (index < first) return header;
            final row = index - first;
            if (row >= rows) return footer;
            if (columns == 1) return itemBuilder(context, row);
            final second = row * 2 + 1;
            return _CardPair(
              itemBuilder(context, row * 2),
              second < itemCount ? itemBuilder(context, second) : null,
              equalHeight: equalHeight,
            );
          },
        );
      },
    );
  }
}

class _CardPair extends StatelessWidget {
  const _CardPair(this.first, this.second, {this.equalHeight = true});

  final Widget first;
  final Widget? second;
  final bool equalHeight;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      crossAxisAlignment: equalHeight ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        const SizedBox(width: PanelColumns.columnGap),
        Expanded(child: second ?? const SizedBox.shrink()),
      ],
    );
    return equalHeight ? IntrinsicHeight(child: row) : row;
  }
}
