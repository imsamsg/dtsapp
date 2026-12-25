import 'package:flutter/material.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/product.dart';

enum ProductBadgeKind { category, status, stock }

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
        switch (product.stockLevel) {
          case StockLevel.inStock:
            return ('In Stock', AppTone.success);
          case StockLevel.lowStock:
            return ('Low Stock', AppTone.warning);
          case StockLevel.outOfStock:
            return ('Out of Stock', AppTone.danger);
        }
    }
  }
}
