import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/info_section_card.dart';
import '../../domain/entities/product.dart';
import '../providers/product_providers.dart';
import '../widgets/product_badge.dart';
import '../widgets/product_image.dart';

class ProductDetailPage extends ConsumerWidget {
  const ProductDetailPage({
    super.key,
    required this.companyId,
    required this.productTypeCode,
    required this.productCode,
  });

  final String companyId;
  final String productTypeCode;
  final String productCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final args = (companyId: companyId, productTypeCode: productTypeCode, productCode: productCode);
    final productAsync = ref.watch(productDetailProvider(args));

    return AppPageScaffold(
      currentPath: '/products',
      eyebrow: productCode,
      title: 'Product Detail',
      showBack: true,
      trailing: [
        if (productAsync.hasValue)
          AppHeaderAction(
            icon: Icons.edit_outlined,
            label: 'Edit',
            onPressed: () => context.push('/products/$companyId/$productTypeCode/$productCode/edit'),
          ),
      ],
      body: productAsync.when(
        data: (product) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AspectRatio(
              aspectRatio: 2,
              child: ProductImage(imageUrl: product.imageUrl, heroTag: product.heroTag, borderRadius: AppRadii.card, fallbackIconSize: 56),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ProductBadge(product: product, kind: ProductBadgeKind.category),
                ProductBadge(product: product, kind: ProductBadgeKind.stock),
                if (product.status != ProductStatus.active) ProductBadge(product: product, kind: ProductBadgeKind.status),
              ],
            ),
            const SizedBox(height: 12),
            Text(product.productTitle, style: Theme.of(context).textTheme.headlineSmall),
            if (product.productBrand.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(product.productBrand, style: TextStyle(color: t.muted, fontSize: 14)),
            ],
            const SizedBox(height: 20),
            InfoSectionCard(
              title: 'Details',
              rows: [('Code', product.productCode), ('Barcode', product.productBarcode), ('UOM', product.uom)],
            ),
            const SizedBox(height: 12),
            InfoSectionCard(
              title: 'Pricing',
              rows: [
                ('Price (incl. GST)', '\$${product.priceWithGst.toStringAsFixed(2)}'),
                ('Price (excl. GST)', '\$${product.priceWithoutGst.toStringAsFixed(2)}'),
                ('Cost', '\$${product.cost.toStringAsFixed(2)}'),
                ('Qty on hand', product.qtyOnHand.toStringAsFixed(0)),
              ],
            ),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorView(
          message: error is ApiException ? error.message : 'An unexpected error occurred.',
          onRetry: () => ref.invalidate(productDetailProvider(args)),
        ),
      ),
    );
  }
}
