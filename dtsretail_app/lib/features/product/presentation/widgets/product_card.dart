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

const _pictureWidth = 88.0;
const _minHeight = 116.0;
const _textPadding = EdgeInsets.fromLTRB(_pictureWidth + 12, 10, 12, 10);

/// Catalogue result. The picture fills the left side edge to edge, with the
/// product type over its top and the nett marker over its bottom.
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
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          Positioned(left: 0, top: 0, bottom: 0, width: _pictureWidth, child: _picture()),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _minHeight),
            child: Padding(
              padding: _textPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.productTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, height: 1.25),
                  ),
                  const SizedBox(height: 3),
                  if (product.productBrand.isNotEmpty)
                    Text(product.productBrand, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
                  Text(
                    '${product.productCode} · ${product.uom}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                  const SizedBox(height: 6),
                  // Wraps so large text sizes and long prices never overflow.
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '\$${product.priceWithGst.toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                      ),
                      StatusPill(
                        label: '${product.qtyOnHand.toStringAsFixed(0)} available',
                        tone: stockLevelTone(product.stockLevel),
                      ),
                      if (product.status != ProductStatus.active)
                        ProductBadge(product: product, kind: ProductBadgeKind.status),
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

  Widget _picture() => Stack(
    fit: StackFit.expand,
    children: [
      ProductImage(
        imageUrl: product.imageUrl,
        heroTag: product.heroTag,
        borderRadius: AppRadii.card,
        fallbackIconSize: 30,
      ),
      if (product.productTypeCode.isNotEmpty)
        Positioned(
          left: 6,
          right: 6,
          top: 7,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0x99101422),
                borderRadius: BorderRadius.circular(AppRadii.pill),
              ),
              child: Text(
                product.productTypeCode,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      if (product.isNettPrice) const Positioned(left: 6, right: 6, bottom: 7, child: Center(child: NettPill())),
    ],
  );
}

/// Placeholder with the shape of a [ProductCard], shown while results load.
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget block(double? width, double height, [double radius = 6]) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: t.skeleton, borderRadius: BorderRadius.circular(radius)),
    );
    return AppCard(
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: _minHeight,
        child: Stack(
          children: [
            block(_pictureWidth, _minHeight, AppRadii.card),
            Padding(
              padding: _textPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  block(double.infinity, 16),
                  const SizedBox(height: 10),
                  block(120, 12),
                  const Spacer(),
                  block(90, 20),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
