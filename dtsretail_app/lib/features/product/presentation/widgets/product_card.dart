import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../quick_add/presentation/stock_menu_button.dart';
import '../../domain/entities/product.dart';
import '../providers/product_insights_providers.dart';
import 'product_badge.dart';
import 'product_image.dart';

/// One product with a large cover, for the card layout of the results.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, required this.onTap, this.selected = false, this.heroTag});

  final Product product;
  final VoidCallback onTap;

  /// Open beside the results.
  final bool selected;

  /// The product's own when null. See `ProductRow.heroTag`.
  final String? heroTag;

  /// Height of the picture for a card [width] wide: 70% of a book cover,
  /// which is half again as tall as it is wide.
  static double coverHeightFor(double width) => width * 1.5 * .7;

  /// Every card in a grid has this height, which leaves room for two lines of
  /// title at the text size chosen on the device.
  static double heightFor(BuildContext context, {required double width}) =>
      coverHeightFor(width) + 50 + MediaQuery.textScalerOf(context).scale(96);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      var cover = coverHeightFor(width);
      // In a box shorter than the grid gives, the text keeps its room.
      if (constraints.maxHeight.isFinite) {
        final text = heightFor(context, width: width) - cover;
        cover = cover.clamp(0.0, (constraints.maxHeight - text).clamp(72.0, double.infinity));
      }
      return _card(context, cover);
    },
  );

  Widget _card(BuildContext context, double cover) {
    final t = context.tokens;
    return CustomPaint(
      foregroundPainter: _OutlinePainter(selected: selected),
      child: AppCard(
        onTap: onTap,
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: cover, child: _cover(t)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(9, 8, 9, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      product.productTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    _CodeRow(
                      icon: Icon(Icons.sell_outlined, size: 15, color: t.muted),
                      name: 'SKU',
                      value: product.productCode,
                    ),
                    if (product.productBarcode.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      _CodeRow(
                        icon: CustomPaint(size: const Size(15, 12), painter: _BarsPainter(t.muted)),
                        name: 'Barcode',
                        value: product.productBarcode,
                      ),
                    ],
                    const Spacer(),
                    Divider(height: 13, thickness: 1, color: t.border),
                    _amounts(context, t),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _amounts(BuildContext context, AppTokens t) => SizedBox(
    height: MediaQuery.textScalerOf(context).scale(28) + 9,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _PriceBox(product: product)),
        const SizedBox(width: 5),
        Expanded(child: _CostBox(cost: product.cost)),
        const SizedBox(width: 5),
        SizedBox(width: 32, child: StockMenuButton(product: product)),
      ],
    ),
  );

  Widget _cover(AppTokens t) => ColoredBox(
    color: t.skeleton,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ProductImage(
          imageUrl: product.imageUrl,
          heroTag: heroTag ?? product.heroTag,
          borderRadius: 0,
          fallbackIconSize: 30,
          // Most book covers have the title at the top.
          alignment: Alignment.topCenter,
        ),
        Positioned(
          left: 7,
          right: 7,
          top: 7,
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(fit: BoxFit.scaleDown, child: _typePill()),
                ),
              ),
              if (product.isNettPrice) const Padding(padding: EdgeInsets.only(left: 4), child: NettPill()),
            ],
          ),
        ),
        Positioned(
          left: 7,
          right: 7,
          bottom: 7,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (product.status != ProductStatus.active)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: ProductBadge(product: product, kind: ProductBadgeKind.status),
                  ),
                ),
              Row(
                children: [
                  if (product.isOnPromo) const PromoBadge(),
                  Expanded(
                    child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: _stockPill(t)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  static const _shadow = [BoxShadow(color: Color(0x24111638), blurRadius: 5, offset: Offset(0, 2))];

  Widget _typePill() {
    final code = product.productTypeCode.trim();
    if (code.isEmpty) return const SizedBox.shrink();
    final (label, icon) = switch (code.toUpperCase()) {
      'BOOK' || 'BK' => ('Book', Icons.menu_book_rounded),
      'MAGAZINE' || 'MAG' || 'MG' => ('Magazine', Icons.newspaper_rounded),
      _ => (code, Icons.sell_outlined),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: _shadow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _stockPill(AppTokens t) {
    final qty = product.qtyOnHand;
    final available = qty > 0;
    final fg = available ? t.successFg : t.dangerFg;
    final bg = available ? t.successBg : t.dangerBg;
    final number = qty == qty.truncateToDouble() ? qty.toStringAsFixed(0) : qty.toString();
    return Container(
      padding: EdgeInsets.fromLTRB(9, 4, available ? 4 : 9, 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: fg.withValues(alpha: .2)),
        boxShadow: _shadow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 7, color: fg),
          const SizedBox(width: 5),
          Text(
            available ? 'In Stock' : 'No Stock',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
          ),
          if (available) ...[
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: AppColors.success, borderRadius: BorderRadius.circular(20)),
              child: Text(
                number,
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

ShapeBorder _boxShape(Color line) => RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(9),
  side: BorderSide(color: line),
);

String _money(double value) => 'S\$ ${value.toStringAsFixed(2)}';

class _CodeRow extends StatelessWidget {
  const _CodeRow({required this.icon, required this.name, required this.value});

  final Widget icon;
  final String name;
  final String value;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$name $value',
    excludeSemantics: true,
    child: Row(
      children: [
        SizedBox(width: 16, child: Center(child: icon)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, height: 1.25, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    ),
  );
}

/// The price with GST, on yellow when it is nett.
class _PriceBox extends StatelessWidget {
  const _PriceBox({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final nett = product.isNettPrice;
    final color = nett ? t.nettFg : t.primary;
    final text = _money(product.priceWithGst);
    return Semantics(
      label: '${nett ? 'Nett price' : 'Price'} $text',
      excludeSemantics: true,
      child: DecoratedBox(
        key: nett ? const Key('nett_price') : null,
        decoration: ShapeDecoration(
          color: nett ? t.nettBg : t.bg,
          shape: _boxShape(nett ? color.withValues(alpha: .35) : t.border),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              text,
              style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows a lock unless the user may see the cost.
class _CostBox extends ConsumerWidget {
  const _CostBox({required this.cost});

  final double cost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final visible = ref.watch(canViewCostProvider).valueOrNull ?? false;
    final box = DecoratedBox(
      decoration: ShapeDecoration(color: t.bg, shape: _boxShape(t.border)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            crossAxisAlignment: visible ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              Text(
                'COST',
                style: TextStyle(
                  color: t.muted,
                  fontSize: 9,
                  height: 1.15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: .6,
                ),
              ),
              if (visible)
                Text(_money(cost), style: const TextStyle(fontSize: 12, height: 1.25, fontWeight: FontWeight.w600))
              else
                Icon(Icons.lock_outline_rounded, size: 14, color: t.muted),
            ],
          ),
        ),
      ),
    );
    if (visible) return box;
    return Tooltip(message: 'You do not have permission to see this price', child: box);
  }
}

/// The coloured line around a card, or a plain accent when it is selected.
class _OutlinePainter extends CustomPainter {
  const _OutlinePainter({required this.selected});

  final bool selected;

  static const _colors = SweepGradient(
    colors: [
      Color(0xFF5BA8F5),
      Color(0xFF34B27B),
      Color(0xFFF2A33A),
      Color(0xFFEF5A6F),
      Color(0xFF8B7CF6),
      Color(0xFF5B8DEF),
      Color(0xFF5BA8F5),
    ],
    stops: [0, .15, .28, .38, .52, .75, 1],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final width = selected ? 3.0 : 1.8;
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    if (selected) {
      paint.color = AppColors.primaryFill;
    } else {
      paint.shader = _colors.createShader(rect);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(width / 2), Radius.circular(AppRadii.card - width / 2)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_OutlinePainter old) => old.selected != selected;
}

/// A small barcode, which the Material icons do not have.
class _BarsPainter extends CustomPainter {
  const _BarsPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const bars = [(0.0, 2.0), (3.0, 1.0), (5.0, 1.0), (7.0, 2.0), (10.0, 1.0), (12.0, 1.0), (14.0, 1.0)];
    for (final (x, width) in bars) {
      canvas.drawRect(Rect.fromLTWH(x, 0, width, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.color != color;
}

/// Placeholder with the shape of a [ProductCard], shown while results load.
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const AppCard(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1 / (1.5 * .7),
          child: SkeletonBox(height: double.infinity, radius: 0),
        ),
        Padding(
          padding: EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [SkeletonBox(height: 14), SizedBox(height: 8), SkeletonBox(width: 80, height: 11)],
          ),
        ),
      ],
    ),
  );
}
