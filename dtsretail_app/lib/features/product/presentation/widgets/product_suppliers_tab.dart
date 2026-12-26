import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../domain/entities/product_insights.dart';
import '../providers/product_insights_providers.dart';
import 'cost_text.dart';
import 'icon_field.dart';
import 'product_tabs.dart';

class ProductSuppliersTab extends ConsumerStatefulWidget {
  const ProductSuppliersTab({super.key, required this.productKey});

  final ProductKey productKey;

  @override
  ConsumerState<ProductSuppliersTab> createState() => _ProductSuppliersTabState();
}

class _ProductSuppliersTabState extends ConsumerState<ProductSuppliersTab> {
  /// Prices in the company's currency rather than each supplier's own.
  bool _local = true;

  @override
  Widget build(BuildContext context) {
    final provider = productSuppliersProvider(widget.productKey);
    return TabContent(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      builder: (suppliers) => Column(
        children: [
          TabHeading(
            icon: Icons.local_shipping_outlined,
            title: 'Suppliers (${suppliers.length})',
            caption: _local ? "Local prices at today's rate" : "Prices in the supplier's currency",
            trailing: suppliers.isEmpty
                ? null
                : SizedBox(
                    width: 104,
                    child: SegmentedTabs(
                      labels: const ['LC', 'FC'],
                      selected: _local ? 0 : 1,
                      onChanged: (index) => setState(() => _local = index == 0),
                    ),
                  ),
          ),
          if (suppliers.isEmpty) const TabEmpty('No suppliers are linked to this product.'),
          for (final supplier in suppliers) ...[
            const SizedBox(height: 10),
            _SupplierCard(supplier: supplier, local: _local),
          ],
        ],
      ),
    );
  }
}

class _SupplierCard extends StatelessWidget {
  const _SupplierCard({required this.supplier, required this.local});

  final SupplierPrice supplier;
  final bool local;

  /// Without a rate the supplier's own currency is all there is to show.
  bool get _converted => local && supplier.rate != null;

  String _foreign(double amount) => '${supplier.currency} ${amount.toStringAsFixed(2)}'.trim();

  String _amount(double amount) => _converted ? '\$${(amount * supplier.rate!).toStringAsFixed(2)}' : _foreign(amount);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const value = TextStyle(fontSize: 14, fontWeight: FontWeight.w700);
    final small = TextStyle(color: t.muted, fontSize: 12);
    final note = _converted && !supplier.isLocal
        ? '${_foreign(supplier.price)} @ ${supplier.rate!.toStringAsFixed(4)}'
        : local && supplier.rate == null && supplier.currency.isNotEmpty
        ? 'No exchange rate'
        : null;
    return AppCard(
      padding: const EdgeInsets.all(14),
      selected: supplier.isDefault,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: t.fill, borderRadius: BorderRadius.circular(10)),
                child: Text(
                  supplier.name.characters.firstOrNull?.toUpperCase() ?? '?',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      supplier.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      [
                        supplier.code,
                        if ((supplier.leadTimeDays ?? 0) > 0) '${supplier.leadTimeDays} days lead time',
                      ].join(' · '),
                      style: small,
                    ),
                  ],
                ),
              ),
              if (supplier.isDefault) const StatusPill(label: 'Default', tone: AppTone.info),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: IconField(
                  icon: Icons.attach_money_rounded,
                  label: 'Price',
                  child: CostText(_amount(supplier.price), style: value),
                ),
              ),
              Expanded(
                flex: 2,
                child: IconField(
                  icon: Icons.percent_rounded,
                  label: 'Disc',
                  child: CostText(supplier.discount.isEmpty ? '–' : supplier.discount, style: value),
                ),
              ),
              Expanded(
                flex: 3,
                child: IconField(
                  icon: Icons.calculate_outlined,
                  label: 'Nett',
                  child: CostText(_amount(supplier.nett), style: value),
                ),
              ),
            ],
          ),
          if (note != null) ...[const SizedBox(height: 6), _CostNote(note, style: small)],
        ],
      ),
    );
  }
}

/// Left out entirely when prices are locked, as one lock per price is enough.
class _CostNote extends ConsumerWidget {
  const _CostNote(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = ref.watch(canViewCostProvider).valueOrNull ?? false;
    return visible ? Text(text, style: style) : const SizedBox.shrink();
  }
}
