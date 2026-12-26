import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../providers/product_providers.dart';
import '../widgets/product_summary.dart';
import '../widgets/product_tabs.dart';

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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            PanelColumns(
              gap: 14,
              left: [ProductSummary(product: product, productKey: args)],
              right: [ProductTabs(product: product, productKey: args)],
            ),
          ],
        ),
        loading: () => const ProductSummarySkeleton(),
        error: (error, _) => AppErrorView(
          message: error is ApiException ? error.message : 'An unexpected error occurred.',
          onRetry: () => ref.invalidate(productDetailProvider(args)),
        ),
      ),
    );
  }
}
