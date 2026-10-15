import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/product.dart';
import 'product_badge.dart';
import 'product_image.dart';

/// Availability line colour shared by catalogue and picker rows.
Color stockLevelColor(BuildContext context, StockLevel level) {
  final t = context.tokens;
  return switch (level) {
    StockLevel.inStock => t.successFg,
    StockLevel.lowStock => t.warningFg,
    StockLevel.outOfStock => t.dangerFg,
  };
}

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            height: 52,
            child: ProductImage(
              imageUrl: product.imageUrl,
              heroTag: product.heroTag,
              borderRadius: AppRadii.control,
              fallbackIconSize: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.productTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  '${product.productCode} · ${product.uom}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${product.qtyOnHand.toStringAsFixed(0)} available',
                      style: TextStyle(
                        color: stockLevelColor(context, product.stockLevel),
                        fontSize: 12,
                      ),
                    ),
                    if (product.status != ProductStatus.active)
                      ProductBadge(product: product, kind: ProductBadgeKind.status),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: t.muted),
        ],
      ),
    );
  }
}
