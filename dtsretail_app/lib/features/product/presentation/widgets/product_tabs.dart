import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/product.dart';
import '../providers/product_insights_providers.dart';
import 'product_info_tab.dart';
import 'product_movements_tab.dart';
import 'product_stock_tab.dart';
import 'product_suppliers_tab.dart';

/// Tabbed panel under the product summary. A tab loads when it is first opened.
class ProductTabs extends StatefulWidget {
  const ProductTabs({super.key, required this.product, required this.productKey});

  final Product product;
  final ProductKey productKey;

  @override
  State<ProductTabs> createState() => _ProductTabsState();
}

class _ProductTabsState extends State<ProductTabs> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedTabs(
          labels: const ['Info', 'Suppliers', 'Stock', 'Recent'],
          icons: const [
            Icons.info_outline_rounded,
            Icons.local_shipping_outlined,
            Icons.warehouse_outlined,
            Icons.schedule_rounded,
          ],
          selected: _selected,
          onChanged: (index) => setState(() => _selected = index),
        ),
        const SizedBox(height: 12),
        switch (_selected) {
          0 => ProductInfoTab(product: widget.product),
          1 => ProductSuppliersTab(productKey: widget.productKey),
          2 => ProductStockTab(productKey: widget.productKey),
          _ => ProductMovementsTab(productKey: widget.productKey),
        },
      ],
    );
  }
}

/// Loading, error and data states sized for a tab instead of a whole screen.
class TabContent<T> extends StatelessWidget {
  const TabContent({super.key, required this.value, required this.onRetry, required this.builder});

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) {
    return value.when(
      data: builder,
      loading: () => Semantics(
        label: 'Loading',
        child: const Column(
          children: [
            SkeletonBox(width: double.infinity, height: 44, radius: AppRadii.control),
            SizedBox(height: 10),
            SkeletonBox(width: double.infinity, height: 120, radius: AppRadii.card),
            SizedBox(height: 10),
            SkeletonBox(width: double.infinity, height: 120, radius: AppRadii.card),
          ],
        ),
      ),
      error: (error, _) => AppCard(
        child: Column(
          children: [
            Text(
              error is ApiException ? error.message : 'Unable to load this tab. Please try again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.tokens.muted),
            ),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Heading row used by the tabs: icon tile, title, caption and a trailing widget.
class TabHeading extends StatelessWidget {
  const TabHeading({super.key, required this.icon, required this.title, this.caption, this.trailing});

  final IconData icon;
  final String title;
  final String? caption;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 18, color: t.primary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              if (caption != null) Text(caption!, style: TextStyle(color: t.muted, fontSize: 12)),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class TabEmpty extends StatelessWidget {
  const TabEmpty(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(color: context.tokens.muted),
      ),
    );
  }
}
