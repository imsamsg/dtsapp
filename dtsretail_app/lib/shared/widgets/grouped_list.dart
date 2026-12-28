import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

/// Where a row sits in its group, and whether there is room for columns.
typedef RowPlace = ({bool first, bool last, bool wide});

/// One row of a group. Rows share one outline and are split by thin lines, so
/// they take less room than a card each. Build long groups with
/// [GroupedListView] and short ones with [GroupedRows].
class GroupedRow extends StatelessWidget {
  const GroupedRow({
    super.key,
    required this.child,
    this.first = true,
    this.last = true,
    this.onTap,
    this.color,
    this.padding,
  });

  final Widget child;
  final bool first;
  final bool last;
  final VoidCallback? onTap;

  /// Behind the row. The normal surface when null.
  final Color? color;

  /// The row size chosen in settings when null.
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    BorderRadius corners(double radius) => BorderRadius.vertical(
      top: first ? Radius.circular(radius) : Radius.zero,
      bottom: last ? Radius.circular(radius) : Radius.zero,
    );
    return Container(
      // What shows of this colour round the surface is the outline.
      decoration: BoxDecoration(color: t.border, borderRadius: corners(AppRadii.card)),
      padding: EdgeInsets.fromLTRB(1, first ? 1 : 0, 1, 1),
      child: Material(
        color: color ?? t.surface,
        borderRadius: corners(AppRadii.card - 1),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: padding ?? EdgeInsets.symmetric(horizontal: 12, vertical: context.rowGap),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A short group of rows.
class GroupedRows extends StatelessWidget {
  const GroupedRows({super.key, required this.itemCount, required this.itemBuilder});

  final int itemCount;
  final Widget Function(BuildContext context, int index, RowPlace place) itemBuilder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < itemCount; i++)
          itemBuilder(context, i, (
            first: i == 0,
            last: i == itemCount - 1,
            wide: constraints.maxWidth >= GroupedListView.tableWidth,
          )),
      ],
    ),
  );
}

/// A scrolling group of rows, which builds only what is on screen. With room
/// for columns, [heading] stays at the top while the rows move under it.
class GroupedListView extends StatelessWidget {
  const GroupedListView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.header,
    this.heading,
    this.footer,
    this.controller,
    this.wideFrom = tableWidth,
    this.padding = const EdgeInsets.fromLTRB(12, 4, 12, 20),
  });

  final int itemCount;
  final Widget Function(BuildContext context, int index, RowPlace place) itemBuilder;
  final Widget? header;
  final Widget? heading;
  final Widget? footer;
  final ScrollController? controller;
  final EdgeInsets padding;

  /// The width from which rows show columns.
  final double wideFrom;

  /// Narrower than this, a row stacks its details under the title.
  static const tableWidth = 740.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth - padding.horizontal >= wideFrom;
      final hasHeading = wide && heading != null && itemCount > 0;
      final sides = EdgeInsets.only(left: padding.left, right: padding.right);
      return CustomScrollView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: sides.copyWith(top: padding.top),
            sliver: SliverToBoxAdapter(child: header),
          ),
          if (hasHeading)
            PinnedHeaderSliver(
              child: ColoredBox(
                color: context.tokens.bg,
                child: Padding(
                  padding: sides,
                  child: GroupedRow(
                    last: false,
                    color: Color.alphaBlend(context.tokens.bg.withValues(alpha: .6), context.tokens.surface),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: context.tokens.muted, fontSize: 12, fontWeight: FontWeight.w600),
                      child: heading!,
                    ),
                  ),
                ),
              ),
            ),
          SliverPadding(
            padding: sides,
            sliver: SliverList.builder(
              itemCount: itemCount,
              itemBuilder: (context, index) => itemBuilder(context, index, (
                first: index == 0 && !hasHeading,
                last: index == itemCount - 1,
                wide: wide,
              )),
            ),
          ),
          SliverPadding(
            padding: sides.copyWith(bottom: padding.bottom),
            sliver: SliverToBoxAdapter(child: footer),
          ),
        ],
      );
    },
  );
}

/// A column of fixed width in a wide row or its heading.
class RowCell extends StatelessWidget {
  const RowCell({super.key, required this.width, required this.child, this.end = false});

  final double width;
  final Widget child;

  /// Keeps numbers on one edge.
  final bool end;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    padding: const EdgeInsets.only(left: 12),
    alignment: end ? Alignment.centerRight : Alignment.centerLeft,
    child: child,
  );
}

/// Label, then a value and an arrow when it opens something.
class LinkRow extends StatelessWidget {
  const LinkRow({
    super.key,
    required this.label,
    required this.place,
    this.icon,
    this.iconColor,
    this.value,
    this.trailing,
    this.onTap,
  });

  final String label;
  final RowPlace place;
  final IconData? icon;
  final Color? iconColor;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GroupedRow(
      first: place.first,
      last: place.last,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Row(
            children: [
              if (icon != null) ...[Icon(icon, size: 20, color: iconColor ?? t.primary), const SizedBox(width: 12)],
              Expanded(
                child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              ),
              if (value case final value?) ...[
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
                  child: Text(
                    value,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.muted, fontSize: 13),
                  ),
                ),
              ],
              ?trailing,
              if (onTap != null) ...[
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, size: 20, color: t.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
