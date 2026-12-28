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

/// Marks a nett price. Filled, so it stands out on the nett background too.
class NettPill extends StatelessWidget {
  const NettPill({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: AppColors.nettFill, borderRadius: BorderRadius.circular(AppRadii.small)),
      child: const Text(
        'NETT',
        style: TextStyle(color: AppColors.onNettFill, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .4),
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
