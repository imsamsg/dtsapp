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

/// Catalogue result: cover-shaped image, title, codes, price and stock.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final muted = TextStyle(color: t.muted, fontSize: 12);
    return AppCard(
      onTap: onTap,
      tone: product.isNettPrice ? AppTone.nett : null,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            height: 108,
            child: ProductImage(
              imageUrl: product.imageUrl,
              heroTag: product.heroTag,
              borderRadius: AppRadii.control,
              fallbackIconSize: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.productTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, height: 1.3),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    product.productTypeCode,
                    if (product.productBrand.isNotEmpty) product.productBrand,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted,
                ),
                const SizedBox(height: 2),
                Text(
                  '${product.productCode} · ${product.uom}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted,
                ),
                const SizedBox(height: 10),
                // Wraps so large text sizes and long prices never overflow.
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '\$${product.priceWithGst.toStringAsFixed(2)}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                    ),
                    if (product.isNettPrice) const NettPill(),
                    StatusPill(
                      label: '${product.qtyOnHand.toStringAsFixed(0)} available',
                      tone: switch (product.stockLevel) {
                        StockLevel.inStock => AppTone.success,
                        StockLevel.lowStock => AppTone.warning,
                        StockLevel.outOfStock => AppTone.danger,
                      },
                    ),
                    if (product.status != ProductStatus.active)
                      ProductBadge(product: product, kind: ProductBadgeKind.status),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Placeholder with the shape of a [ProductCard], shown while results load.
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget block(double width, double height, [double radius = 6]) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: t.skeleton, borderRadius: BorderRadius.circular(radius)),
    );
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          block(80, 108, AppRadii.control),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                block(double.infinity, 16),
                const SizedBox(height: 10),
                block(120, 12),
                const SizedBox(height: 30),
                block(90, 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
