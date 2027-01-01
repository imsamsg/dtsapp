import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../authentication/domain/entities/auth_session.dart';
import '../../product/domain/entities/product.dart';
import '../../product/presentation/providers/product_insights_providers.dart';
import '../domain/quick_add.dart';
import 'adjustment_section.dart';
import 'document_section.dart';
import 'quick_add_providers.dart';
import 'quick_add_widgets.dart';

/// The toast to show once the sheet is closed.
class QuickAddDone {
  const QuickAddDone(this.title, this.message);

  final String title;
  final String message;
}

class QuickAddSheet extends ConsumerStatefulWidget {
  const QuickAddSheet({super.key, required this.session, required this.product, this.notice});

  final AuthSession session;
  final Product product;

  /// Why the kept document was dropped.
  final String? notice;

  @override
  ConsumerState<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends ConsumerState<QuickAddSheet> {
  late final _notifier = ref.read(
    quickAddProvider((companyId: widget.session.companyId, branchId: widget.session.branchId)).notifier,
  );
  late QuickAddType _type = _notifier.lastType;

  /// The warehouse the pick, count or adjustment below is about.
  String? _warehouse;

  void _choose(QuickAddType type) {
    if (type == _type) return;
    setState(() {
      _type = type;
      _warehouse = null;
    });
    _notifier.rememberType(type);
  }

  void _useWarehouse(String? code) {
    if (code == _warehouse) return;
    // Told while the section is still building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _warehouse = code);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final product = widget.product;
    final key = (
      companyId: widget.session.companyId,
      productTypeCode: product.productTypeCode,
      productCode: product.productCode,
    );
    final stock = ref.watch(productStockProvider(key)).valueOrNull;
    final here = stock?.warehouses.where((w) => w.code == _warehouse).firstOrNull;
    final detail = [
      '# ${product.productCode}',
      if (here != null) '${here.code} ${here.onHand}',
      'All ${stock?.totalOnHand ?? quickQty(product.qtyOnHand)}',
    ].join(' · ');

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: t.border, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 6),
              QuickAddProductHeader(product: product, detail: detail, onClose: () => Navigator.of(context).pop()),
              if (widget.notice case final notice?)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(notice, style: TextStyle(color: t.warningFg, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              const QuickAddLabel('Add to'),
              Row(
                children: [
                  for (final type in QuickAddType.values) ...[
                    if (type.index > 0) const SizedBox(width: 8),
                    Expanded(child: _tile(type)),
                  ],
                ],
              ),
              if (_type == QuickAddType.adj)
                AdjustmentSection(session: widget.session, product: product, onWarehouse: _useWarehouse)
              else
                DocumentSection(
                  key: ValueKey(_type),
                  type: _type,
                  session: widget.session,
                  product: product,
                  onWarehouse: _useWarehouse,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(QuickAddType type) {
    final t = context.tokens;
    final selected = type == _type;
    final color = selected ? t.primary : t.muted;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? t.tint : t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          side: BorderSide(color: selected ? t.primary : t.border, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('quick_add_${type.name}'),
          onTap: () => _choose(type),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
            child: Column(
              children: [
                Icon(quickAddIcon(type), size: 24, color: color),
                const SizedBox(height: 3),
                Text(type.label, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
