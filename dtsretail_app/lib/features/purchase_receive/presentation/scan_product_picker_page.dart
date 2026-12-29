import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/grouped_list.dart';
import '../../product/domain/entities/product.dart';
import '../../product/domain/product_search_key.dart';
import '../../product/presentation/providers/product_providers.dart';
import '../../product/presentation/widgets/product_thumb.dart';
import '../domain/scanned_invoice.dart';

ScanProduct scanProductOf(Product p) => ScanProduct(
  productTypeCode: p.productTypeCode,
  productCode: p.productCode,
  title: p.productTitle,
  barcode: p.productBarcode,
  imageUrl: p.imageUrl,
  price: p.priceWithGst,
  isNettPrice: p.isNettPrice,
);

/// Lets the user say which product a scanned line is, when its code matched
/// several products or none. Lists the matches, searches the catalogue, and
/// offers a new product. Pops the chosen [ScanProduct].
class ScanProductPickerPage extends ConsumerStatefulWidget {
  const ScanProductPickerPage({
    super.key,
    required this.companyId,
    required this.item,
    required this.onNewProduct,
  });

  final String companyId;
  final ScannedItem item;

  /// Opens the new product page; returns the product made, or null.
  final Future<ScanProduct?> Function(BuildContext context) onNewProduct;

  @override
  ConsumerState<ScanProductPickerPage> createState() => _ScanProductPickerPageState();
}

class _ScanProductPickerPageState extends ConsumerState<ScanProductPickerPage> {
  late final _search = TextEditingController(
    text: widget.item.products.isEmpty ? (widget.item.description.isNotEmpty ? widget.item.description : widget.item.code) : '',
  );
  List<ScanProduct>? _results;
  String? _error;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    if (widget.item.products.isEmpty && _search.text.trim().isNotEmpty) _run();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final text = _search.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final found = await ref.read(productRepositoryProvider).search(
        companyId: widget.companyId,
        searchString: text,
        searchKey: ProductSearchKey.any,
        page: 0,
        size: 30,
      );
      if (mounted) setState(() => _results = [for (final p in found.items) if (!p.isDiscontinued) scanProductOf(p)]);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not search: $error');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _newProduct() async {
    final made = await widget.onNewProduct(context);
    if (made != null && mounted) Navigator.of(context).pop(made);
  }

  Widget _rows(List<ScanProduct> products) => GroupedRows(
    itemCount: products.length,
    itemBuilder: (context, index, place) {
      final p = products[index];
      final t = context.tokens;
      return GroupedRow(
        first: place.first,
        last: place.last,
        onTap: () => Navigator.of(context).pop(p),
        child: Row(
          children: [
            ProductThumb(
              companyId: widget.companyId,
              productTypeCode: p.productTypeCode,
              productCode: p.productCode,
              imageUrl: p.imageUrl,
              heroPrefix: 'scan-pick',
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                    [p.productTypeCode, p.productCode, if (p.barcode.isNotEmpty) p.barcode].join(' · '),
                    style: TextStyle(color: t.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: t.muted),
          ],
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final item = widget.item;
    final several = item.products.length > 1;
    final results = _results;
    return Scaffold(
      appBar: AppBar(title: const Text('Which product is this?')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                if (item.code.isNotEmpty && item.code != item.label)
                  Text('Code ${item.code}', style: TextStyle(color: t.muted, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (several) ...[
            BannerCard(
              tone: AppTone.info,
              icon: Icons.call_split_rounded,
              title: '${item.products.length} products have the code ${item.code}. Choose the one delivered.',
            ),
            const SizedBox(height: 8),
            _rows(item.products),
            const SizedBox(height: 16),
            Text('Or search the catalogue', style: TextStyle(color: t.muted, fontSize: 13)),
            const SizedBox(height: 6),
          ] else
            BannerCard(
              tone: AppTone.warning,
              icon: Icons.search_off_rounded,
              title: item.code.isEmpty
                  ? 'No product code was read for this line. Search for it, or add it as a new product.'
                  : 'No product has the code ${item.code}. Search for it, or add it as a new product.',
            ),
          if (!several) const SizedBox(height: 10),
          AppSearchField(
            hint: 'Title, code or barcode',
            controller: _search,
            onSubmitted: (_) => _run(),
          ),
          const SizedBox(height: 10),
          if (_searching)
            const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            BannerCard(tone: AppTone.danger, icon: Icons.error_outline_rounded, title: _error!)
          else if (results != null && results.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text('Nothing in the catalogue matches.', style: TextStyle(color: t.muted)),
            )
          else if (results != null)
            _rows(results),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: TintedButton(
            key: const Key('scan_new_product'),
            label: 'Add as a new product',
            icon: Icons.add_box_outlined,
            onPressed: _newProduct,
          ),
        ),
      ),
    );
  }
}
