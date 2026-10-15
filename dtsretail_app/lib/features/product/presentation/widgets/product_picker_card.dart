import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/product.dart';
import 'product_card.dart';
import 'product_image.dart';

class ProductPickerCard extends StatelessWidget {
  const ProductPickerCard({super.key, required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            SizedBox(
              width: 52,
              height: 52,
              child: ProductImage(
                imageUrl: product.imageUrl,
                heroTag: '${product.heroTag}-picker',
                borderRadius: AppRadii.control,
                fallbackIconSize: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.productTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(product.productCode, style: TextStyle(fontSize: 12, color: t.muted)),
                  if (product.productBarcode.isNotEmpty)
                    Text(product.productBarcode, style: TextStyle(fontSize: 11, color: t.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Qty: ${product.qtyOnHand.toStringAsFixed(0)}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: stockLevelColor(context, product.stockLevel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
