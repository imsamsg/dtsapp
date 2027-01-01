import 'package:flutter/material.dart';
import '../../../app/theme/app_theme.dart';
import '../../product/domain/entities/product.dart';
import 'quick_add_flow.dart';
import 'stock_panel.dart';

/// The Stock button of a product card or row: its balance, or Quick Add.
class StockMenuButton extends StatelessWidget {
  const StockMenuButton({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    PopupMenuItem<String> item(String value, IconData icon, String title, String subtitle) => PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, color: t.primary),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                Text(subtitle, style: TextStyle(color: t.muted, fontSize: 11.5)),
              ],
            ),
          ),
        ],
      ),
    );
    return Material(
      color: t.tint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(color: t.primary.withValues(alpha: .3)),
      ),
      clipBehavior: Clip.antiAlias,
      child: PopupMenuButton<String>(
        tooltip: 'Stock',
        padding: EdgeInsets.zero,
        position: PopupMenuPosition.under,
        onSelected: (value) =>
            value == 'balance' ? showStockPanel(context, product) : startQuickAdd(context, product),
        itemBuilder: (_) => [
          item('balance', Icons.warehouse_outlined, 'Stock balance', 'Balances and transactions'),
          item('add', Icons.add_box_outlined, 'Quick Add', 'Adj, Count or Pick'),
        ],
        child: Center(child: Icon(Icons.inventory_outlined, size: 18, color: t.primary)),
      ),
    );
  }
}
