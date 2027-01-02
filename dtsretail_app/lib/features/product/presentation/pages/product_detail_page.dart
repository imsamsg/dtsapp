import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../quick_add/presentation/quick_add_doc_button.dart';
import '../../../quick_add/presentation/quick_add_flow.dart';
import '../../../quick_add/presentation/stock_panel.dart';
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
    final product = ref.watch(productDetailProvider(args)).valueOrNull;

    return AppPageScaffold(
      currentPath: '/products',
      title: 'Product',
      showBack: true,
      trailing: [
        if (product != null) ...[
          AppHeaderAction(
            icon: Icons.warehouse_outlined,
            label: 'Stock balance',
            onPressed: () => showStockPanel(context, product, onProductPage: true),
          ),
          AppHeaderAction(
            icon: Icons.add_box_outlined,
            label: 'Quick Add',
            onPressed: () => startQuickAdd(context, product),
          ),
        ],
      ],
      floatingActionButton: const QuickAddDocButton(),
      floatingActionButtonLocation: quickAddTabLocation,
      body: ProductDetailView(productKey: args),
    );
  }
}
