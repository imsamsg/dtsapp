import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/product_filter.dart';
import '../widgets/product_filter_option_sheet.dart';

/// Full-screen product filter. Pops with the chosen [ProductFilter] on
/// Search, or with nothing when the user goes back.
class ProductFilterPage extends ConsumerStatefulWidget {
  const ProductFilterPage({super.key, this.initial = const ProductFilter()});

  final ProductFilter initial;

  @override
  ConsumerState<ProductFilterPage> createState() => _ProductFilterPageState();
}

class _ProductFilterPageState extends ConsumerState<ProductFilterPage> {
  final _code = TextEditingController();
  final _title = TextEditingController();
  final _minPrice = TextEditingController();
  final _maxPrice = TextEditingController();
  late ProductMatchMode _matchMode;
  late Map<ProductFilterField, ProductFilterOption> _options;
  late bool _nettOnly;
  late bool _shopifyOnly;
  ProductFilterStatus? _status;
  String? _priceError;

  @override
  void initState() {
    super.initState();
    _load(widget.initial);
  }

  @override
  void dispose() {
    _code.dispose();
    _title.dispose();
    _minPrice.dispose();
    _maxPrice.dispose();
    super.dispose();
  }

  void _load(ProductFilter filter) {
    _code.text = filter.code;
    _title.text = filter.title;
    _minPrice.text = filter.minPrice?.toStringAsFixed(2) ?? '';
    _maxPrice.text = filter.maxPrice?.toStringAsFixed(2) ?? '';
    _matchMode = filter.matchMode;
    _options = {...filter.options};
    _nettOnly = filter.nettOnly;
    _shopifyOnly = filter.shopifyOnly;
    _status = filter.status;
    _priceError = null;
  }

  void _search() {
    final min = double.tryParse(_minPrice.text);
    final max = double.tryParse(_maxPrice.text);
    final invalid = (min == null && _minPrice.text.isNotEmpty) || (max == null && _maxPrice.text.isNotEmpty);
    if (invalid || (min != null && max != null && min > max)) {
      setState(
        () => _priceError = invalid ? 'Enter a price such as 12.50' : 'The lowest price is above the highest price',
      );
      return;
    }
    Navigator.of(context).pop(
      ProductFilter(
        matchMode: _matchMode,
        code: _code.text.trim(),
        title: _title.text.trim(),
        options: _options,
        nettOnly: _nettOnly,
        shopifyOnly: _shopifyOnly,
        minPrice: min,
        maxPrice: max,
        status: _status,
      ),
    );
  }

  Future<void> _pick(ProductFilterField field) async {
    final auth = ref.read(authStateProvider);
    if (auth is! AuthAuthenticated) return;
    FocusScope.of(context).unfocus();
    final choice = await showProductFilterOptions(
      context,
      companyId: auth.session.companyId,
      field: field,
      selected: _options[field],
    );
    if (choice == null || !mounted) return;
    setState(() {
      if (choice.option case final option?) {
        _options[field] = option;
      } else {
        _options.remove(field);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final findBy = _section('Find by', [
      SegmentedTabs(
        labels: [for (final mode in ProductMatchMode.values) mode.label],
        selected: _matchMode.index,
        onChanged: (index) => setState(() => _matchMode = ProductMatchMode.values[index]),
      ),
      Text('Applies to code and title', style: TextStyle(color: t.muted, fontSize: 12)),
      _pair(_textField(_code, 'SKU / code'), _picker(ProductFilterField.productType)),
      _textField(_title, 'Title', hint: 'Book or magazine title'),
    ]);
    final catalogue = _section('Catalogue', [
      _picker(ProductFilterField.category),
      _picker(ProductFilterField.publisher),
      _pair(_picker(ProductFilterField.binding), _picker(ProductFilterField.originCurrency)),
      _picker(ProductFilterField.supplier),
    ]);
    final price = _section('Price and channel', [
      _pair(_priceField(_minPrice, 'Lowest price'), _priceField(_maxPrice, 'Highest price')),
      if (_priceError != null) Text(_priceError!, style: TextStyle(color: t.dangerFg, fontSize: 13)),
      _toggle('Nett price only', _nettOnly, (value) => _nettOnly = value),
      _toggle('On Shopify only', _shopifyOnly, (value) => _shopifyOnly = value),
    ]);
    final status = _section('Status', [
      SegmentedTabs(
        labels: ['Any', for (final status in ProductFilterStatus.values) status.label],
        selected: _status == null ? 0 : _status!.index + 1,
        onChanged: (index) => setState(() => _status = index == 0 ? null : ProductFilterStatus.values[index - 1]),
      ),
    ]);
    return AppPageScaffold(
      currentPath: '/products',
      eyebrow: 'Catalogue',
      title: 'Filter products',
      showBack: true,
      showBottomNav: false,
      showWarehouse: false,
      bottomBar: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _load(const ProductFilter())),
                icon: const Icon(Icons.filter_alt_off_outlined, size: 20),
                label: const Text('Clear'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: FilledButton.icon(
                onPressed: _search,
                icon: const Icon(Icons.search_rounded, size: 20),
                label: const Text('Search'),
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Text('Leave a field on Any to ignore it.', style: TextStyle(color: t.muted, fontSize: 14)),
          const SizedBox(height: 12),
          PanelColumns(
            gap: 14,
            left: [findBy, price],
            right: [catalogue, status],
            single: [findBy, catalogue, price, status],
          ),
        ],
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          for (final child in children) ...[const SizedBox(height: 14), child],
        ],
      ),
    );
  }

  Widget _pair(Widget left, Widget right) {
    return Row(
      children: [
        Expanded(child: left),
        const SizedBox(width: 12),
        Expanded(child: right),
      ],
    );
  }

  Widget _textField(TextEditingController controller, String label, {String hint = 'Any'}) {
    return TextField(
      controller: controller,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => _search(),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        floatingLabelBehavior: FloatingLabelBehavior.always,
      ),
    );
  }

  Widget _priceField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => _search(),
      decoration: InputDecoration(
        labelText: label,
        hintText: 'Any',
        prefixText: '\$ ',
        floatingLabelBehavior: FloatingLabelBehavior.always,
      ),
    );
  }

  Widget _picker(ProductFilterField field) {
    final t = context.tokens;
    final option = _options[field];
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.control),
        onTap: () => _pick(field),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: field.label,
            floatingLabelBehavior: FloatingLabelBehavior.always,
            suffixIcon: Icon(Icons.expand_more_rounded, color: t.muted),
          ),
          child: Text(
            option?.label ?? 'Any',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 15, color: option == null ? t.muted : t.text),
          ),
        ),
      ),
    );
  }

  Widget _toggle(String label, bool value, void Function(bool) assign) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
      value: value,
      onChanged: (next) => setState(() => assign(next)),
    );
  }
}
