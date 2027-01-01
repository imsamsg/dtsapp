import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/product.dart';

enum ProductBadgeKind { category, status, stock }

String stockLevelLabel(StockLevel level) => switch (level) {
  StockLevel.inStock => 'In Stock',
  StockLevel.lowStock => 'Low Stock',
  StockLevel.outOfStock => 'Out of Stock',
};

AppTone stockLevelTone(StockLevel level) => switch (level) {
  StockLevel.inStock => AppTone.success,
  StockLevel.lowStock => AppTone.warning,
  StockLevel.outOfStock => AppTone.danger,
};

/// Marks a nett price. Filled, so it reads on a picture too.
class NettPill extends StatelessWidget {
  const NettPill({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 2, 6, 2),
      decoration: BoxDecoration(color: AppColors.nettFill, borderRadius: BorderRadius.circular(AppRadii.small)),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock_outline_rounded, size: 11, color: AppColors.onNettFill),
          SizedBox(width: 3),
          Text(
            'NETT',
            style: TextStyle(color: AppColors.onNettFill, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .4),
          ),
        ],
      ),
    );
  }
}

/// Shows that the product is on a promotion: an orange PROMO badge, filled
/// like NETT so it reads on a picture too.
class PromoBadge extends StatelessWidget {
  const PromoBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'On promotion',
      child: Semantics(
        label: 'On promotion',
        excludeSemantics: true,
        child: Container(
          key: const Key('promo_badge'),
          padding: const EdgeInsets.fromLTRB(4, 2, 6, 2),
          decoration: BoxDecoration(color: AppColors.promoFill, borderRadius: BorderRadius.circular(AppRadii.small)),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.local_offer_rounded, size: 11, color: Colors.white),
              SizedBox(width: 3),
              Text(
                'PROMO',
                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The price with GST. A nett price sits on its own yellow chip; the rest of
/// the row or panel keeps its colour.
class PriceTag extends StatelessWidget {
  const PriceTag({super.key, required this.product, this.fontSize = 15, this.color});

  final Product product;
  final double fontSize;

  /// For a price that is not nett.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final text = '\$${product.priceWithGst.toStringAsFixed(2)}';
    final style = TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700, color: color);
    if (!product.isNettPrice) return Text(text, style: style);
    final t = context.tokens;
    return Semantics(
      label: 'Nett price $text',
      excludeSemantics: true,
      child: Container(
        key: const Key('nett_price'),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: t.nettBg,
          border: Border.all(color: t.nettFg.withValues(alpha: .35)),
          borderRadius: BorderRadius.circular(AppRadii.small),
        ),
        child: Text(text, style: style.copyWith(color: t.nettFg)),
      ),
    );
  }
}

/// The product type, such as BOOK, over the corner of a cover.
class TypeBadge extends StatelessWidget {
  const TypeBadge({super.key, required this.type});

  final String type;

  @override
  Widget build(BuildContext context) {
    if (type.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: const Color(0xCC192137), borderRadius: BorderRadius.circular(AppRadii.small)),
      child: Text(
        type,
        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: .4),
      ),
    );
  }
}

/// A code with its icon in front, such as the SKU or the barcode.
class CodeLabel extends StatelessWidget {
  const CodeLabel({super.key, required this.icon, required this.name, required this.value});

  static const skuIcon = Icons.tag_rounded;
  static const barcodeIcon = Icons.view_week_outlined;

  final IconData icon;
  final String name;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      label: '$name $value',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: t.muted),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// "42 left", or "Out of stock" at zero. Below zero it shows the number, as
/// that needs a correction rather than an order.
class StockPill extends StatelessWidget {
  const StockPill({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) => StatusPill(
    label: product.qtyOnHand == 0 ? 'Out of stock' : '${product.qtyOnHand.toStringAsFixed(0)} left',
    tone: stockLevelTone(product.stockLevel),
  );
}

class ProductBadge extends StatelessWidget {
  const ProductBadge({super.key, required this.product, required this.kind});

  final Product product;
  final ProductBadgeKind kind;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = _labelAndTone();
    return StatusPill(label: label, tone: tone);
  }

  (String, AppTone) _labelAndTone() {
    switch (kind) {
      case ProductBadgeKind.category:
        return (product.productTypeCode, AppTone.neutral);
      case ProductBadgeKind.status:
        switch (product.status) {
          case ProductStatus.active:
            return ('Active', AppTone.success);
          case ProductStatus.inactive:
            return ('Inactive', AppTone.neutral);
          case ProductStatus.discontinued:
            return ('Discontinued', AppTone.danger);
        }
      case ProductBadgeKind.stock:
        return (stockLevelLabel(product.stockLevel), stockLevelTone(product.stockLevel));
    }
  }
}
