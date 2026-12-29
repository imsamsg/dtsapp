import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/widgets/app_page_scaffold.dart';
import '../domain/stock_balance.dart';
import 'stock_balance_page.dart';
import 'stock_item_view.dart';

/// One product's stock on its own page. [product] comes from the list; without
/// it, as when the address is opened directly, only the codes are known.
class StockItemPage extends ConsumerWidget {
  const StockItemPage({
    super.key,
    required this.companyId,
    required this.productTypeCode,
    required this.productCode,
    this.product,
  });

  final String companyId;
  final String productTypeCode;
  final String productCode;
  final ProductBalance? product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppPageScaffold(
      currentPath: StockBalancePage.path,
      title: 'Stock balance',
      showBack: true,
      body: StockItemView(
        product:
            product ??
            ProductBalance(
              companyId: companyId,
              productTypeCode: productTypeCode,
              productCode: productCode,
              title: '',
              barcode: '',
              imageUrl: null,
              onHand: 0,
              available: 0,
              warehouses: const [],
            ),
      ),
    );
  }
}
