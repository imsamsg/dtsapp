import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../../quick_add/presentation/quick_add_doc_button.dart';
import '../providers/product_insights_providers.dart';
import '../providers/product_providers.dart';
import 'product_summary.dart';
import 'product_tabs.dart';

/// Everything about one product, on its own page or beside a list.
class ProductDetailView extends ConsumerWidget {
  const ProductDetailView({super.key, required this.productKey});

  final ProductKey productKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(productDetailProvider(productKey))
        .when(
          data: (product) => ListView(
            padding: EdgeInsets.fromLTRB(12, 12, 12, 20 + quickAddClearance(ref)),
            children: [
              PanelColumns(
                left: [ProductSummary(product: product, productKey: productKey)],
                right: [ProductTabs(product: product, productKey: productKey)],
              ),
            ],
          ),
          loading: () => const ProductSummarySkeleton(),
          error: (error, _) => AppErrorView(
            message: error is ApiException ? error.message : 'An unexpected error occurred.',
            onRetry: () => ref.invalidate(productDetailProvider(productKey)),
          ),
        );
  }
}
