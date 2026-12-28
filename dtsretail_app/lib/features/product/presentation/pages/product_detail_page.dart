import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../providers/product_providers.dart';
import '../widgets/product_detail_view.dart';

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
    final args = (companyId: companyId, productTypeCode: productTypeCode, productCode: productCode);
    final hasProduct = ref.watch(productDetailProvider(args).select((product) => product.hasValue));

    return AppPageScaffold(
      currentPath: '/products',
      title: 'Product',
      showBack: true,
      trailing: [
        if (hasProduct)
          AppHeaderAction(
            icon: Icons.edit_outlined,
            label: 'Edit',
            onPressed: () => context.push('/products/$companyId/$productTypeCode/$productCode/edit'),
          ),
      ],
      body: ProductDetailView(productKey: args),
    );
  }
}
