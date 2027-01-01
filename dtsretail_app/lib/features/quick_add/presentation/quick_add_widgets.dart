import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/api_exception.dart';
import '../../product/domain/entities/product.dart';
import '../../product/presentation/widgets/product_image.dart';
import '../data/quick_add_service.dart';
import '../domain/quick_add.dart';

IconData quickAddIcon(QuickAddType type) => switch (type) {
  QuickAddType.adj => Icons.exposure,
  QuickAddType.count => Icons.fact_check_outlined,
  QuickAddType.pick => Icons.shopping_basket_outlined,
};

String quickQty(double qty) => qty % 1 == 0 ? qty.toStringAsFixed(0) : qty.toString();

/// "today" or "31 Dec", from a server date.
String shortDay(String date) {
  final day = DateTime.tryParse(date);
  if (day == null) return '';
  final now = DateTime.now();
  return day.year == now.year && day.month == now.month && day.day == now.day
      ? 'today'
      : DateFormat('d MMM').format(day);
}

String quickAddError(Object error) => switch (error) {
  ApiException() => error.message,
  DocumentNotOpen() => error.toString(),
  _ => 'Something went wrong. Please try again.',
};

/// Picture, title and a line about the product, as on top of the sheet.
class QuickAddProductHeader extends StatelessWidget {
  const QuickAddProductHeader({super.key, required this.product, required this.detail, this.onClose});

  final Product product;
  final String detail;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: 36,
        height: 48,
        child: ProductImage(
          imageUrl: product.imageUrl,
          heroTag: '${product.heroTag}-quick-add',
          borderRadius: 6,
          fallbackIconSize: 18,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              product.productTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(detail, style: TextStyle(color: context.tokens.muted, fontSize: 12)),
          ],
        ),
      ),
      if (onClose != null)
        IconButton(tooltip: 'Close', onPressed: onClose, icon: Icon(Icons.close_rounded, color: context.tokens.muted)),
    ],
  );
}

class QuickAddLabel extends StatelessWidget {
  const QuickAddLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 12, 0, 6),
    child: Text(text, style: TextStyle(color: context.tokens.muted, fontSize: 12, fontWeight: FontWeight.w600)),
  );
}

/// An outlined box showing what is chosen, like a drop-down.
class QuickAddField extends StatelessWidget {
  const QuickAddField({super.key, required this.icon, required this.title, this.subtitle, this.open, this.trailing});

  final IconData icon;
  final String title;
  final String? subtitle;

  /// Shows a chevron, up or down. No chevron when null.
  final bool? open;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: open == true ? t.primary : t.border, width: 1.5),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: t.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                if (subtitle case final subtitle?)
                  Text(subtitle, style: TextStyle(color: t.muted, fontSize: 12)),
              ],
            ),
          ),
          ?trailing,
          if (open case final open?)
            Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: t.muted),
        ],
      ),
    );
  }
}
