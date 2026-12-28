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

  static const _coverHeight = 158.0;

  /// Every card in a grid has this height, which leaves room for two lines of
  /// title at the text size chosen on the device.
  static double heightFor(BuildContext context) => _coverHeight + 28 + MediaQuery.textScalerOf(context).scale(90);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppCard(
      onTap: onTap,
      selected: selected,
      tone: product.isNettPrice ? AppTone.nett : null,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: _coverHeight, child: _cover(t)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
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
                  Text(
                    product.productCode,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.muted, fontSize: 12),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Text(
                        '\$${product.priceWithGst.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Align(alignment: Alignment.centerRight, child: StockPill(product: product)),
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
    color: product.isNettPrice ? Colors.transparent : t.skeleton,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Padding(
          padding: product.imageUrl == null ? EdgeInsets.zero : const EdgeInsets.symmetric(vertical: 8),
          child: ProductImage(
            imageUrl: product.imageUrl,
            heroTag: heroTag ?? product.heroTag,
            borderRadius: 0,
            fallbackIconSize: 34,
            fit: BoxFit.contain,
          ),
        ),
        if (product.isNettPrice) const Positioned(right: 8, bottom: 8, child: NettPill()),
        if (product.status != ProductStatus.active)
          Positioned(
            left: 8,
            top: 8,
            child: ProductBadge(product: product, kind: ProductBadgeKind.status),
          ),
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
