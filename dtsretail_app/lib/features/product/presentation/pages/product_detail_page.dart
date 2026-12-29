import 'package:flutter/material.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../widgets/product_detail_view.dart';

class ProductDetailPage extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final args = (companyId: companyId, productTypeCode: productTypeCode, productCode: productCode);

    return AppPageScaffold(
      currentPath: '/products',
      title: 'Product',
      showBack: true,
      body: ProductDetailView(productKey: args),
    );
  }
}
