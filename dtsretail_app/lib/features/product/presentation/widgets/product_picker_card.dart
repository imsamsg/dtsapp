import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../domain/entities/product.dart';
import 'product_image.dart';

class ProductPickerCard extends StatelessWidget {
  const ProductPickerCard({super.key, required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: ProductImage(
                imageUrl: product.imageUrl,
                heroTag: '${product.heroTag}-picker',
                borderRadius: 10,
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
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(product.productCode, style: const TextStyle(fontSize: 12, color: AppColors.neutral)),
                  if (product.productBarcode.isNotEmpty)
                    Text(product.productBarcode, style: const TextStyle(fontSize: 11, color: AppColors.neutral)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text('Qty: ${product.qtyOnHand.toStringAsFixed(0)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
