import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';

/// Light, dark, or the same as the device, each shown as a small screen.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key, required this.mode, required this.onChanged});

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;

  static const _options = [
    (ThemeMode.light, 'Light', [AppTokens.light]),
    (ThemeMode.dark, 'Dark', [AppTokens.dark]),
    (ThemeMode.system, 'Auto', [AppTokens.light, AppTokens.dark]),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      child: Column(
        children: [
          Row(
            children: [
              for (final (index, (value, label, previews)) in _options.indexed) ...[
                if (index > 0) const SizedBox(width: 10),
                Expanded(child: _option(t, value, label, previews)),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text('Auto follows your device setting.', style: TextStyle(color: t.muted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _option(AppTokens t, ThemeMode value, String label, List<AppTokens> previews) {
    final selected = mode == value;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.control),
        onTap: () => onChanged(value),
        child: Column(
          children: [
            Container(
              height: 84,
              // Drawn over the preview so its corners stay clean.
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(color: selected ? t.primary : t.border, width: selected ? 2 : 1),
              ),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadii.control)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final preview in previews) Expanded(child: _Preview(preview))],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[Icon(Icons.check_circle_rounded, size: 16, color: t.primary), const SizedBox(width: 4)],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? t.primary : t.text,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview(this.tokens);

  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    Widget bar(double widthFactor, double height, Color color) => FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
      ),
    );
    return ColoredBox(
      color: tokens.bg,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            bar(.7, 5, tokens.text),
            const SizedBox(height: 8),
            bar(1, 20, tokens.surface),
            const SizedBox(height: 6),
            bar(1, 12, tokens.fill),
          ],
        ),
      ),
    );
  }
}
