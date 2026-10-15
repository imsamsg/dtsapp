import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

enum AppTone { neutral, info, success, warning, danger }

/// Background / foreground pair for [tone] in the current theme.
(Color bg, Color fg) toneColors(BuildContext context, AppTone tone) {
  final t = context.tokens;
  return switch (tone) {
    AppTone.neutral => (t.bg, t.muted),
    AppTone.info => (t.tint, t.primary),
    AppTone.success => (t.successBg, t.successFg),
    AppTone.warning => (t.warningBg, t.warningFg),
    AppTone.danger => (t.dangerBg, t.dangerFg),
  };
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, this.tone = AppTone.neutral});

  final String label;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          label,
          style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// Surface with the Figma card border and radius. Pass [selected] for the
/// indigo outline used by chosen warehouses and picked products.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.selected = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.card),
      side: BorderSide(
        color: selected ? AppColors.primaryFill : t.border,
        width: selected ? 2 : 1,
      ),
    );
    return Material(
      color: t.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class BannerCard extends StatelessWidget {
  const BannerCard({
    super.key,
    required this.tone,
    required this.title,
    this.message,
    this.icon,
  });

  final AppTone tone;
  final String title;
  final String? message;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: fg,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    message!,
                    style: TextStyle(color: fg, fontSize: 13, height: 1.4),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {super.key, this.trailing, this.onTrailingTap});

  final String title;
  final String? trailing;
  final VoidCallback? onTrailingTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        if (trailing != null)
          InkWell(
            onTap: onTrailingTap,
            child: Text(
              trailing!,
              style: TextStyle(
                color: onTrailingTap == null ? t.muted : t.primary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

class KeyValueRow extends StatelessWidget {
  const KeyValueRow(this.label, this.value, {super.key, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: t.muted, fontSize: 13)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: valueColor ?? t.text,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.hint,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.onScan,
    this.onClear,
    this.fieldKey,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onScan;
  final VoidCallback? onClear;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return TextField(
      key: fieldKey,
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(Icons.search_rounded, color: t.muted),
        suffixIcon: onClear != null
            ? IconButton(
                tooltip: 'Clear search',
                icon: Icon(Icons.close_rounded, color: t.primary),
                onPressed: onClear,
              )
            : onScan != null
            ? IconButton(
                tooltip: 'Scan barcode',
                icon: Icon(Icons.qr_code_scanner_rounded, color: t.primary),
                onPressed: onScan,
              )
            : null,
      ),
    );
  }
}

/// Pill-style segmented control from the Figma list screens.
class SegmentedTabs extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: t.skeleton,
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected ? t.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadii.control - 2),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: i == selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: i == selected ? t.primary : t.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Full-width soft button (tint background, accent text) used for secondary
/// actions such as "Edit pick", "Scan barcode" and "Review again".
class TintedButton extends StatelessWidget {
  const TintedButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.tone = AppTone.info,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppTone tone;
  final double height;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    return SizedBox(
      height: height,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: bg.withValues(alpha: .5),
          minimumSize: Size.fromHeight(height),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }
}

/// Figma-style confirmation dialog: tinted icon tile, title, message, optional
/// summary card and stacked full-width actions.
Future<T?> showAppDialog<T>(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
  required List<Widget> actions,
  AppTone tone = AppTone.info,
  List<(String, String)> summary = const [],
}) {
  return showDialog<T>(
    context: context,
    builder: (context) {
      final t = context.tokens;
      final (bg, fg) = toneColors(context, tone);
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                ),
                child: Icon(icon, color: fg, size: 22),
              ),
              const SizedBox(height: 14),
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                message,
                style: TextStyle(color: t.muted, fontSize: 14, height: 1.5),
              ),
              if (summary.isNotEmpty) ...[
                const SizedBox(height: 14),
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Column(
                    children: [for (final (k, v) in summary) KeyValueRow(k, v)],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                actions[i],
              ],
            ],
          ),
        ),
      );
    },
  );
}
