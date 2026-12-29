import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/product.dart';
import 'product_badge.dart';
import 'product_image.dart';

/// One product with a large cover, for the card layout of the results.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, required this.onTap, this.selected = false, this.heroTag});

  final Product product;
  final VoidCallback onTap;

  /// Open beside the results.
  final bool selected;

  /// The product's own when null. See `ProductRow.heroTag`.
  final String? heroTag;

  static const _coverHeight = 116.0;

  /// Every card in a grid has this height, which leaves room for two lines of
  /// title at the text size chosen on the device.
  static double heightFor(BuildContext context) => _coverHeight + 16 + MediaQuery.textScalerOf(context).scale(98);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppCard(
      onTap: onTap,
      selected: selected,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: _coverHeight, child: _cover(t)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(9, 8, 9, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.productTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  CodeLabel(icon: CodeLabel.skuIcon, name: 'SKU', value: product.productCode),
                  if (product.productBarcode.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    CodeLabel(icon: CodeLabel.barcodeIcon, name: 'Barcode', value: product.productBarcode),
                  ],
                  const Spacer(),
                  Row(
                    children: [
                      PriceTag(product: product, fontSize: 14),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: StockPill(product: product),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cover(AppTokens t) => ColoredBox(
    color: t.skeleton,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Padding(
          padding: product.imageUrl == null ? EdgeInsets.zero : const EdgeInsets.symmetric(vertical: 6),
          child: ProductImage(
            imageUrl: product.imageUrl,
            heroTag: heroTag ?? product.heroTag,
            borderRadius: 0,
            fallbackIconSize: 30,
            fit: BoxFit.contain,
          ),
        ),
        Positioned(
          left: 6,
          top: 6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TypeBadge(type: product.productTypeCode),
              if (product.status != ProductStatus.active) ...[
                const SizedBox(height: 4),
                ProductBadge(product: product, kind: ProductBadgeKind.status),
              ],
            ],
          ),
        ),
        if (product.isOnPromo) const Positioned(right: 6, top: 6, child: PromoIcon(size: 24)),
        if (product.isNettPrice) const Positioned(right: 6, bottom: 6, child: NettPill()),
      ],
    ),
  );
}

/// Placeholder with the shape of a [ProductCard], shown while results load.
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const AppCard(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SkeletonBox(height: ProductCard._coverHeight, radius: 0),
        Padding(
          padding: EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [SkeletonBox(height: 14), SizedBox(height: 8), SkeletonBox(width: 80, height: 11)],
          ),
        ),
      ],
    ),
  );
}
