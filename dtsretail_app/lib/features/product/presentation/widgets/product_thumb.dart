import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../providers/product_providers.dart';
import 'product_image.dart';

/// A small product picture for an item row. When [imageUrl] is not known, as
/// for items the server sends back, it looks the product up.
class ProductThumb extends ConsumerWidget {
  const ProductThumb({
    super.key,
    required this.companyId,
    required this.productTypeCode,
    required this.productCode,
    this.imageUrl,
    this.heroPrefix = 'thumb',
  });

  final String companyId;
  final String productTypeCode;
  final String productCode;
  final String? imageUrl;

  /// Keeps the picture's hero tag apart from the product's own.
  final String heroPrefix;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url =
        imageUrl ??
        ref
            .watch(
              productDetailProvider((companyId: companyId, productTypeCode: productTypeCode, productCode: productCode)),
            )
            .valueOrNull
            ?.imageUrl;
    return SizedBox(
      width: 36,
      height: 48,
      child: ProductImage(
        imageUrl: url,
        heroTag: '$heroPrefix-$productTypeCode-$productCode',
        borderRadius: 5,
        fallbackIconSize: 18,
      ),
    );
  }
}

/// An icon and a short value, such as the price on an item's second row.
class IconValue extends StatelessWidget {
  const IconValue({super.key, required this.icon, required this.label, required this.text, this.strong = false});

  final IconData icon;

  /// Read out in place of the icon.
  final String label;
  final String text;

  /// The row's main amount, darker and bolder.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      label: '$label $text',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: strong ? t.primary : t.muted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: strong ? 13.5 : 12.5,
                fontWeight: strong ? FontWeight.w700 : FontWeight.w600,
                color: strong ? t.text : t.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
