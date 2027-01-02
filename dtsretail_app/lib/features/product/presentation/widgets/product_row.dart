import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../quick_add/presentation/stock_menu_button.dart';
import '../../domain/entities/product.dart';
import 'product_badge.dart';
import 'product_image.dart';

const _coverWidth = 40.0;
const _coverHeight = 56.0;
const _codeWidth = 116.0;
const _priceWidth = 124.0;
const _stockWidth = 106.0;
const _buttonSize = 36.0;

/// One product in a list, with columns where there is room for a table.
class ProductRow extends StatelessWidget {
  const ProductRow({
    super.key,
    required this.product,
    required this.place,
    required this.onTap,
    this.selected = false,
    this.heroTag,
    this.stockButton = false,
  });

  final Product product;
  final RowPlace place;
  final VoidCallback onTap;

  /// Open beside the list.
  final bool selected;

  /// The product's own when null. Give another one where the product page or
  /// its cover can be on screen with this row.
  final String? heroTag;

  /// Ends the row with the Stock button.
  final bool stockButton;

  /// Column names above a table of rows.
  static const heading = Row(
    children: [
      Expanded(child: Text('Product')),
      RowCell(width: _codeWidth, child: Text('Code')),
      RowCell(width: _priceWidth, end: true, child: Text('Price')),
      RowCell(width: _stockWidth, end: true, child: Text('On hand')),
    ],
  );

  /// [heading] for rows with a [stockButton].
  static const headingWithStock = Row(
    children: [
      Expanded(child: heading),
      SizedBox(width: _buttonSize + 8),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cover = SizedBox(
      width: _coverWidth,
      height: _coverHeight,
      child: ProductImage(
        imageUrl: product.imageUrl,
        heroTag: heroTag ?? product.heroTag,
        borderRadius: 6,
        fallbackIconSize: 20,
      ),
    );
    final price = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (product.isOnPromo) ...[const PromoBadge(), const SizedBox(width: 6)],
        if (product.isNettPrice) ...[const NettPill(), const SizedBox(width: 6)],
        PriceTag(product: product),
      ],
    );
    final codes = [
      if (!place.wide) CodeLabel(icon: CodeLabel.skuIcon, name: 'SKU', value: product.productCode),
      if (product.productBarcode.isNotEmpty)
        CodeLabel(icon: CodeLabel.barcodeIcon, name: 'Barcode', value: product.productBarcode),
    ];
    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          product.productTitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w700),
        ),
        if (codes.isNotEmpty) ...[const SizedBox(height: 3), Wrap(spacing: 10, runSpacing: 2, children: codes)],
        if (product.status != ProductStatus.active) ...[
          const SizedBox(height: 3),
          ProductBadge(product: product, kind: ProductBadgeKind.status),
        ],
      ],
    );
    return Semantics(
      selected: selected,
      child: GroupedRow(
        first: place.first,
        last: place.last,
        onTap: onTap,
        color: selected ? t.tint : null,
        child: Row(
          children: [
            cover,
            const SizedBox(width: 10),
            Expanded(child: name),
            if (place.wide) ...[
              RowCell(
                width: _codeWidth,
                child: Text(
                  product.productCode,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              RowCell(
                width: _priceWidth,
                end: true,
                child: FittedBox(fit: BoxFit.scaleDown, child: price),
              ),
              RowCell(
                width: _stockWidth,
                end: true,
                child: StockPill(product: product),
              ),
            ] else ...[
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  price,
                  const SizedBox(height: 5),
                  StockPill(product: product),
                ],
              ),
            ],
            if (stockButton) ...[
              const SizedBox(width: 8),
              SizedBox.square(
                dimension: _buttonSize,
                child: StockMenuButton(product: product),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Placeholder with the shape of a [ProductRow], shown while results load.
class ProductRowSkeleton extends StatelessWidget {
  const ProductRowSkeleton({super.key, required this.place});

  final RowPlace place;

  @override
  Widget build(BuildContext context) => GroupedRow(
    first: place.first,
    last: place.last,
    child: const Row(
      children: [
        SkeletonBox(width: _coverWidth, height: _coverHeight),
        SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [SkeletonBox(height: 14), SizedBox(height: 8), SkeletonBox(width: 110, height: 11)],
          ),
        ),
        SizedBox(width: 24),
        SkeletonBox(width: 58, height: 32),
      ],
    ),
  );
}
