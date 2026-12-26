import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/warehouse/current_warehouse.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/product.dart';
import '../providers/product_insights_providers.dart';
import 'cost_text.dart';
import 'icon_field.dart';
import 'product_badge.dart';
import 'product_image.dart';
import 'product_image_viewer.dart';
import 'product_section.dart';

/// Compact top of the product page: photo with stock pills, title, codes and
/// prices.
class ProductSummary extends StatelessWidget {
  const ProductSummary({super.key, required this.product, required this.productKey});

  final Product product;
  final ProductKey productKey;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Photo(product: product, productKey: productKey),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      [product.productTypeCode, if (product.productBrand.isNotEmpty) product.productBrand].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.muted, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (product.status != ProductStatus.active) ...[
                    const SizedBox(width: 8),
                    ProductBadge(product: product, kind: ProductBadgeKind.status),
                  ],
                ],
              ),
            ),
            EditSectionButton(section: ProductSection.basics, product: product),
          ],
        ),
        Text(product.productTitle, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 20, height: 1.25)),
        const SizedBox(height: 8),
        // One row on a phone; wraps rather than cutting a code short.
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            _Code(icon: Icons.tag_rounded, name: 'SKU', value: product.productCode),
            _Code(icon: Icons.view_week_outlined, name: 'Barcode', value: product.productBarcode),
            _Code(icon: Icons.straighten_rounded, name: 'Unit', value: product.uom),
          ],
        ),
        const SizedBox(height: 12),
        _Prices(product: product),
      ],
    );
  }
}

/// The whole cover over a blurred copy of itself. Tap to see it full screen.
class _Photo extends StatelessWidget {
  const _Photo({required this.product, required this.productKey});

  final Product product;
  final ProductKey productKey;

  @override
  Widget build(BuildContext context) {
    final url = product.imageUrl;
    return Semantics(
      button: url != null,
      label: url == null ? null : 'Open picture',
      child: GestureDetector(
        onTap: url == null ? null : () => showProductImage(context, NetworkImage(url)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: SizedBox(
            height: 210,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: context.tokens.skeleton),
                if (url != null) ...[
                  ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 22, sigmaY: 22, tileMode: TileMode.clamp),
                    // Decoded tiny, as the blur hides the detail anyway.
                    child: Image.network(
                      url,
                      fit: BoxFit.cover,
                      cacheWidth: 64,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                  const ColoredBox(color: Color(0x33101422)),
                ],
                Padding(
                  padding: url == null ? EdgeInsets.zero : const EdgeInsets.symmetric(vertical: 14),
                  child: ProductImage(
                    imageUrl: url,
                    heroTag: product.heroTag,
                    borderRadius: 0,
                    fallbackIconSize: 56,
                    fit: BoxFit.contain,
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: EditSectionButton(section: ProductSection.image, product: product, onPicture: true),
                ),
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 10,
                  child: _StockPills(product: product, productKey: productKey),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Placeholder with the shape of the page, shown while the product loads.
class ProductSummarySkeleton extends StatelessWidget {
  const ProductSummarySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading product',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: const [
          SkeletonBox(height: 210, radius: AppRadii.card),
          SizedBox(height: 16),
          SkeletonBox(height: 22),
          SizedBox(height: 10),
          SkeletonBox(height: 14),
          SizedBox(height: 16),
          SkeletonBox(height: 66, radius: AppRadii.card),
          SizedBox(height: 14),
          SkeletonBox(height: 62, radius: AppRadii.control),
          SizedBox(height: 12),
          SkeletonBox(height: 220, radius: AppRadii.card),
        ],
      ),
    );
  }
}

class _Code extends StatelessWidget {
  const _Code({required this.icon, required this.name, required this.value});

  final IconData icon;
  final String name;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      label: name,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: t.primary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              value.isEmpty ? '–' : value,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _Prices extends StatelessWidget {
  const _Prices({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const value = TextStyle(fontSize: 15, fontWeight: FontWeight.w700);
    Widget line() =>
        Container(width: 1, height: 36, margin: const EdgeInsets.symmetric(horizontal: 10), color: t.border);
    return AppCard(
      tone: product.isNettPrice ? AppTone.nett : null,
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      child: Column(
        children: [
          Row(
            children: [
              Text('Pricing', style: Theme.of(context).textTheme.titleSmall),
              if (product.isNettPrice) ...[const SizedBox(width: 8), const NettPill()],
              const Spacer(),
              EditSectionButton(section: ProductSection.pricing, product: product),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: IconField(
                  icon: Icons.sell_outlined,
                  label: 'Incl. GST',
                  child: Text('\$${product.priceWithGst.toStringAsFixed(2)}', style: value.copyWith(color: t.primary)),
                ),
              ),
              line(),
              Expanded(
                child: IconField(
                  icon: Icons.receipt_long_outlined,
                  label: 'Excl. GST',
                  child: Text('\$${product.priceWithoutGst.toStringAsFixed(2)}', style: value),
                ),
              ),
              line(),
              Expanded(
                child: IconField(
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Cost',
                  child: CostText('\$${product.cost.toStringAsFixed(2)}', style: value),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Stock status, then the quantity in the chosen warehouse or in all of them.
class _StockPills extends ConsumerWidget {
  const _StockPills({required this.product, required this.productKey});

  final Product product;
  final ProductKey productKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(currentWarehouseProvider);
    final stockAsync = ref.watch(productStockProvider(productKey));
    final stock = stockAsync.valueOrNull;

    final StockLevel? level;
    final String quantity;
    if (code == null) {
      final total = stock?.totalOnHand.toDouble() ?? product.qtyOnHand;
      level = product.stockLevelFor(total);
      quantity = total.toStringAsFixed(0);
    } else {
      final warehouse = stock?.warehouse(code);
      level = warehouse?.level;
      quantity = warehouse?.onHand.toString() ?? (stockAsync.hasError ? '–' : '…');
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (level != null) StatusPill(label: stockLevelLabel(level), tone: stockLevelTone(level)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: const Color(0xE6192137), borderRadius: BorderRadius.circular(AppRadii.pill)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.warehouse_outlined, size: 13, color: Colors.white),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  '${code ?? 'ALL'} · $quantity',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
