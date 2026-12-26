import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/services/barcode_scanner_service.dart';
import '../../../../core/services/photo_picker.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/product_filter.dart';
import '../providers/product_insights_providers.dart';
import '../providers/product_providers.dart';
import '../widgets/cost_text.dart';
import '../widgets/product_filter_option_sheet.dart';
import '../widgets/product_image.dart';
import '../widgets/product_image_viewer.dart';
import '../widgets/product_info_tab.dart';
import '../widgets/product_tabs.dart';

class ProductEditPage extends ConsumerWidget {
  const ProductEditPage({super.key, required this.companyId, required this.productTypeCode, required this.productCode});

  final String companyId;
  final String productTypeCode;
  final String productCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final args = (companyId: companyId, productTypeCode: productTypeCode, productCode: productCode);
    return ref
        .watch(productDetailProvider(args))
        .when(
          data: (product) => _EditForm(product: product),
          loading: () => _shell(const Center(child: CircularProgressIndicator())),
          error: (error, _) => _shell(
            AppErrorView(
              message: error is ApiException ? error.message : 'An unexpected error occurred.',
              onRetry: () => ref.invalidate(productDetailProvider(args)),
            ),
          ),
        );
  }

  Widget _shell(Widget body) => AppPageScaffold(
    currentPath: '/products',
    eyebrow: productCode,
    title: 'Edit product',
    showBack: true,
    showWarehouse: false,
    body: body,
  );
}

class _EditForm extends ConsumerStatefulWidget {
  const _EditForm({required this.product});

  final Product product;

  @override
  ConsumerState<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends ConsumerState<_EditForm> {
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;
  String? _error;

  /// Server field name -> the text it started with and the box editing it.
  late final Map<String, (String, TextEditingController)> _fields = {
    for (final (key, value) in [
      ('productTitle', _product.productTitle),
      ('productBarcode', _product.productBarcode),
      ('productUOM', _product.uom),
      ('productReorderLevel', _product.reorderLevel?.toStringAsFixed(0) ?? ''),
      ('productAuthor', _product.author),
      ('pages', _product.pages > 0 ? '${_product.pages}' : ''),
      ('productWeight', _measure(_product.weight)),
      ('productDimLength', _measure(_product.length)),
      ('productDimWidth', _measure(_product.width)),
      ('productDimHeight', _measure(_product.height)),
      ('productPriceWgst', _product.priceWithGst.toStringAsFixed(2)),
      ('productPriceWogst', _product.priceWithoutGst.toStringAsFixed(2)),
      ('productCost', _product.cost.toStringAsFixed(2)),
    ])
      key: (value, TextEditingController(text: value)),
  };

  /// These are whole numbers on the server.
  static const _integers = {'pages', 'productReorderLevel'};
  static const _decimals = {
    'productWeight',
    'productDimLength',
    'productDimWidth',
    'productDimHeight',
    'productPriceWgst',
    'productPriceWogst',
    'productCost',
  };

  late final _binding = ProductFilterOption(code: _product.bindingCode);
  late ProductFilterOption _newBinding = _binding;

  late bool _nett = _product.isNettPrice;

  PickedPhoto? _photo;

  /// Kept so that saving again after a failure does not upload twice.
  String? _uploadedUrl;

  Product get _product => widget.product;

  /// Book fields create a book record on the server, so other types only show
  /// them when they already have one.
  bool get _isBook =>
      _product.productTypeCode == 'BOOK' ||
      _product.author.isNotEmpty ||
      _product.pages > 0 ||
      _product.bindingCode.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _fields['productPriceWgst']!.$2.addListener(_fillPriceWithoutGst);
  }

  /// Percentage in this product's price, or null while it is not known.
  double? get _gstRate => _product.isTaxable ? ref.read(gstRateProvider(_product.companyId)).valueOrNull : 0;

  /// Works the price without GST out of the price with it. The saved figure
  /// stays until the price is changed, unless there is none yet.
  void _fillPriceWithoutGst() {
    final rate = _gstRate;
    if (rate == null) return;
    final (priceBefore, price) = _fields['productPriceWgst']!;
    final (saved, excluding) = _fields['productPriceWogst']!;
    final value = double.tryParse(price.text.trim());
    if (value == null) return;
    final unchanged = value == double.parse(priceBefore) && double.parse(saved) > 0;
    excluding.text = unchanged ? saved : (value * 100 / (100 + rate)).toStringAsFixed(2);
  }

  static String _measure(double value) => value > 0 ? formatMeasure(value) : '';

  @override
  void dispose() {
    for (final (_, controller) in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget _field(String key, String label, {Widget? suffix, String? prefix, String? unit, String? helper, int maxLines = 1}) {
    final readOnly = helper != null;
    final integer = _integers.contains(key);
    final numeric = integer || _decimals.contains(key);
    final (initial, controller) = _fields[key]!;
    return TextFormField(
      key: Key(key),
      controller: controller,
      readOnly: readOnly,
      minLines: 1,
      maxLines: maxLines,
      keyboardType: numeric ? TextInputType.numberWithOptions(decimal: !integer) : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        // Shaded, as it cannot be typed in.
        fillColor: readOnly ? context.tokens.bg : null,
        suffixIcon: suffix,
        prefixText: prefix,
        suffixText: unit,
      ),
      validator: (value) {
        final text = (value ?? '').trim();
        // Clearing a filled box would be silently ignored by the server.
        if (text.isEmpty) return initial.isEmpty ? null : 'Enter a value';
        if (integer && (int.tryParse(text) ?? -1) < 0) return 'Whole number only';
        if (numeric && !((double.tryParse(text) ?? -1) >= 0)) return 'Enter 0 or more';
        return null;
      },
    );
  }

  Object _parse(String key, String text) {
    if (_integers.contains(key)) return int.parse(text);
    return _decimals.contains(key) ? double.parse(text) : text;
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final photo = await ref.read(photoPickerProvider)(context, source, maxSide: 1600, quality: 85);
      if (photo == null || !mounted) return;
      setState(() {
        _photo = photo;
        _uploadedUrl = null;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open that picture. Please try another one.');
    }
  }

  Future<void> _pickBinding() async {
    final choice = await showProductFilterOptions(
      context,
      companyId: _product.companyId,
      field: ProductFilterField.binding,
      selected: _newBinding,
      allowAny: false,
    );
    if (choice?.option case final option? when mounted) setState(() => _newBinding = option);
  }

  Future<void> _save() async {
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      await Scrollable.ensureVisible(invalid.first.context, alignment: .2, duration: const Duration(milliseconds: 250));
      return;
    }
    final auth = ref.read(authStateProvider);
    if (auth is! AuthAuthenticated) return;
    final changes = <String, dynamic>{
      for (final MapEntry(:key, value: (initial, controller)) in _fields.entries)
        if (controller.text.trim() != initial) key: _parse(key, controller.text.trim()),
      if (_newBinding != _binding) 'bindingCode': _newBinding.code,
      if (_nett != _product.isNettPrice) 'productPriceNettYN': _nett,
    };
    final photo = _photo;
    if (changes.isEmpty && photo == null) return Navigator.of(context).pop();

    setState(() {
      _saving = true;
      _error = null;
    });
    final product = _product;
    try {
      if (photo != null) {
        changes['prodImage'] = _uploadedUrl ??= await ref.read(productImageUploaderProvider)(
          product: product,
          bytes: photo.bytes,
          fileName: photo.name,
        );
      }
      await ref.read(productUpdaterProvider)(
        companyId: product.companyId,
        productTypeCode: product.productTypeCode,
        productCode: product.productCode,
        changes: changes,
        userId: auth.session.loginId,
      );
      ref.invalidate(productDetailProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Product saved')));
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save: ${error is ApiException ? error.message : error}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // The rate can arrive after the price was changed.
    ref.listen(gstRateProvider(_product.companyId), (_, _) => _fillPriceWithoutGst());
    final gstRate = _product.isTaxable ? ref.watch(gstRateProvider(_product.companyId)).valueOrNull : 0.0;
    return AppPageScaffold(
      currentPath: '/products',
      eyebrow: widget.product.productCode,
      title: 'Edit product',
      showBack: true,
      showWarehouse: false,
      bottomBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) ...[
            BannerCard(tone: AppTone.danger, icon: Icons.error_outline_rounded, title: _error!),
            const SizedBox(height: 10),
          ],
          FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save changes')),
        ],
      ),
      body: Form(
        key: _formKey,
        // Not a lazy list: every box must exist for the form to check it.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _section(Icons.image_outlined, 'Image', [_imageRow()]),
              const SizedBox(height: 12),
              _section(Icons.info_outline_rounded, 'Product info', [
                _field('productTitle', 'Title', maxLines: 3),
                _field(
                  'productBarcode',
                  'Barcode',
                  suffix: IconButton(
                    tooltip: 'Scan barcode',
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    onPressed: () async {
                      final code = await ref.read(barcodeScannerServiceProvider).scan(context);
                      if (code != null) _fields['productBarcode']!.$2.text = code;
                    },
                  ),
                ),
                _row([_field('productUOM', 'Unit'), _field('productReorderLevel', 'Reorder level')]),
                if (_isBook) ...[
                  _field('productAuthor', 'Authors'),
                  _row([_field('pages', 'Pages'), _bindingPicker()]),
                ],
                _field('productWeight', 'Weight', unit: 'kg'),
                _row([
                  _field('productDimLength', 'Length cm'),
                  _field('productDimWidth', 'Width cm'),
                  _field('productDimHeight', 'Height cm'),
                ]),
              ]),
              const SizedBox(height: 12),
              _section(Icons.sell_outlined, 'Pricing', tone: _nett ? AppTone.nett : null, [
                _nettSwitch(),
                _row([
                  _field('productPriceWgst', 'Incl. GST', prefix: '\$ '),
                  _field(
                    'productPriceWogst',
                    'Excl. GST',
                    prefix: '\$ ',
                    // Typed by hand only when the rate cannot be read.
                    helper: switch (gstRate) {
                      null => null,
                      0 => 'Auto, no GST',
                      final rate => 'Auto, GST ${formatMeasure(rate)}%',
                    },
                  ),
                ]),
                if (ref.watch(canViewCostProvider).valueOrNull ?? false) ...[
                  _field('productCost', 'Cost', prefix: '\$ '),
                  _margin(),
                ] else
                  const InputDecorator(
                    decoration: InputDecoration(labelText: 'Cost'),
                    child: CostText(''),
                  ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _nettSwitch() {
    final t = context.tokens;
    return MergeSemantics(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Nett price', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                Text('No discount applies', style: TextStyle(color: t.muted, fontSize: 12)),
              ],
            ),
          ),
          Switch(
            key: const Key('productPriceNettYN'),
            value: _nett,
            activeTrackColor: t.nettFg,
            onChanged: _saving ? null : (value) => setState(() => _nett = value),
          ),
        ],
      ),
    );
  }

  Widget _section(IconData icon, String title, List<Widget> children, {AppTone? tone}) {
    return AppCard(
      tone: tone,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TabHeading(icon: icon, title: title),
          for (final child in children) ...[const SizedBox(height: 14), child],
        ],
      ),
    );
  }

  Widget _row(List<Widget> children) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const SizedBox(width: 10),
          Expanded(child: child),
        ],
      ],
    );
  }

  Widget _imageRow() {
    final t = context.tokens;
    final photo = _photo;
    final url = _product.imageUrl;
    final ImageProvider? shown = photo != null
        ? MemoryImage(Uint8List.fromList(photo.bytes))
        : url == null
        ? null
        : NetworkImage(url);
    return Row(
      children: [
        Semantics(
          button: shown != null,
          label: shown == null ? null : 'Open picture',
          child: GestureDetector(
            onTap: shown == null ? null : () => showProductImage(context, shown),
            child: SizedBox(
              width: 100,
              height: 134,
              child: photo == null
                  ? ProductImage(imageUrl: url, heroTag: 'edit-${_product.heroTag}', borderRadius: AppRadii.control)
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      child: Image(image: shown!, fit: BoxFit.cover),
                    ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TintedButton(
                label: 'Camera',
                icon: Icons.photo_camera_outlined,
                height: 46,
                onPressed: _saving ? null : () => _pickPhoto(ImageSource.camera),
              ),
              const SizedBox(height: 8),
              TintedButton(
                label: 'Gallery',
                icon: Icons.photo_library_outlined,
                height: 46,
                onPressed: _saving ? null : () => _pickPhoto(ImageSource.gallery),
              ),
              if (photo == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Take a picture or use a stored one.',
                    style: TextStyle(color: t.muted, fontSize: 12, height: 1.4),
                  ),
                )
              else
                TextButton.icon(
                  onPressed: _saving ? null : () => setState(() => _photo = null),
                  icon: const Icon(Icons.undo_rounded, size: 17),
                  label: const Text('Undo new picture'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bindingPicker() {
    final t = context.tokens;
    var label = _newBinding.label;
    if (_newBinding.description.isEmpty && _newBinding.code.isNotEmpty) {
      final args = (companyId: _product.companyId, table: 'binding', code: _newBinding.code);
      label = ref.watch(codeDescriptionProvider(args)).valueOrNull ?? label;
    }
    return Semantics(
      button: true,
      child: InkWell(
        key: const Key('bindingCode'),
        borderRadius: BorderRadius.circular(AppRadii.control),
        onTap: _pickBinding,
        child: InputDecorator(
          isEmpty: label.isEmpty,
          decoration: InputDecoration(
            labelText: 'Binding',
            suffixIcon: Icon(Icons.expand_more_rounded, color: t.muted),
          ),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
  }

  /// Profit as a share of the GST-inclusive price, as the stock overview has it.
  Widget _margin() {
    final price = _fields['productPriceWgst']!.$2;
    final cost = _fields['productCost']!.$2;
    return ListenableBuilder(
      listenable: Listenable.merge([price, cost]),
      builder: (context, _) {
        final p = double.tryParse(price.text.trim()) ?? 0;
        final c = double.tryParse(cost.text.trim());
        final margin = p > 0 && c != null ? (p - c) / p * 100 : null;
        return BannerCard(
          tone: margin != null && margin < 0 ? AppTone.danger : AppTone.success,
          icon: Icons.trending_up_rounded,
          title: margin == null ? 'Margin –' : 'Margin ${margin.toStringAsFixed(1)}%',
        );
      },
    );
  }
}
