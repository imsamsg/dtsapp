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
  const ProductFilterPage({super.key, this.initial = const ProductFilter(), this.panel = false});

  final ProductFilter initial;

  /// Shown in the side panel from [showProductFilterPanel], with a close
  /// button instead of the page header.
  final bool panel;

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
    _options = {...filter.options}..remove(ProductFilterField.productType);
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
      _textField(_code, 'SKU / code'),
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
    final bottom = Row(
      children: [
        Expanded(
          flex: 2,
          // The panel is narrow: the word alone fits there.
          child: widget.panel
              ? OutlinedButton(
                  onPressed: () => setState(() => _load(const ProductFilter())),
                  child: const Text('Clear'),
                )
              : OutlinedButton.icon(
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
    );
    final content = ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
      children: [
        PanelColumns(
          gap: 10,
          left: [findBy, price],
          right: [catalogue, status],
          single: [findBy, catalogue, price, status],
        ),
      ],
    );
    if (widget.panel) return _panel(bottom, content);
    return AppPageScaffold(
      currentPath: '/products',
      title: 'Filter products',
      subtitle: 'Leave a field on Any to ignore it',
      showBack: true,
      showBottomNav: false,
      bottomBar: bottom,
      body: content,
    );
  }

  Widget _panel(Widget bottom, Widget content) {
    final t = context.tokens;
    return Material(
      color: t.bg,
      child: SafeArea(
        left: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
              child: Row(
                children: [
                  Icon(Icons.tune_rounded, size: 22, color: t.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Filter products', style: Theme.of(context).textTheme.titleLarge),
                        Text('Leave a field on Any to ignore it', style: TextStyle(color: t.muted, fontSize: 12)),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('filter_panel_close'),
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: t.border),
            Expanded(child: content),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: t.surface,
                border: Border(top: BorderSide(color: t.border)),
              ),
              child: bottom,
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          for (final child in children) ...[const SizedBox(height: 12), child],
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

/// Opens the filter as a panel that slides in from the right over 70% of the
/// screen, with a shadow on its left edge. Returns the filter to search with,
/// or null when it is closed.
Future<ProductFilter?> showProductFilterPanel(BuildContext context, {ProductFilter initial = const ProductFilter()}) {
  return showGeneralDialog<ProductFilter>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close filters',
    barrierColor: Colors.black38,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (context, _, _) => Align(
      alignment: Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: .7,
        heightFactor: 1,
        child: DecoratedBox(
          key: const Key('filter_panel'),
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.horizontal(left: Radius.circular(AppRadii.card)),
            boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 24, offset: Offset(-6, 0))],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.horizontal(left: Radius.circular(AppRadii.card)),
            child: ProductFilterPage(initial: initial, panel: true),
          ),
        ),
      ),
    ),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(curved),
        child: FadeTransition(opacity: Tween(begin: .6, end: 1.0).animate(curved), child: child),
      );
    },
  );
}
