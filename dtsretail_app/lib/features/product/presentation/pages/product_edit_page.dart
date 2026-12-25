import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/services/barcode_scanner_service.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/product.dart';
import '../providers/product_providers.dart';

class ProductEditPage extends ConsumerWidget {
  const ProductEditPage({
    super.key,
    required this.companyId,
    required this.productTypeCode,
    required this.productCode,
  });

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
      ('productTitle', widget.product.productTitle),
      ('productBarcode', widget.product.productBarcode),
      ('productPriceWgst', widget.product.priceWithGst.toStringAsFixed(2)),
      ('productPriceWogst', widget.product.priceWithoutGst.toStringAsFixed(2)),
      ('productCost', widget.product.cost.toStringAsFixed(2)),
      ('productUOM', widget.product.uom),
      ('productReorderLevel', widget.product.reorderLevel?.toStringAsFixed(0) ?? ''),
    ])
      key: (value, TextEditingController(text: value)),
  };

  static const _numeric = {'productPriceWgst', 'productPriceWogst', 'productCost', 'productReorderLevel'};

  @override
  void dispose() {
    for (final (_, controller) in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget _field(String key, String label, {Widget? suffix}) {
    final numeric = _numeric.contains(key);
    final (initial, controller) = _fields[key]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        key: Key(key),
        controller: controller,
        keyboardType: numeric ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
        decoration: InputDecoration(labelText: label, suffixIcon: suffix),
        validator: (value) {
          final text = (value ?? '').trim();
          // Clearing a filled box would be silently ignored by the server.
          if (text.isEmpty) return initial.isEmpty ? null : 'Enter a value';
          if (numeric && ((double.tryParse(text) ?? -1) < 0)) return 'Enter a number, 0 or more';
          return null;
        },
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = ref.read(authStateProvider);
    if (auth is! AuthAuthenticated) return;
    final changes = <String, dynamic>{
      for (final MapEntry(:key, value: (initial, controller)) in _fields.entries)
        if (controller.text.trim() != initial)
          key: _numeric.contains(key) ? double.parse(controller.text.trim()) : controller.text.trim(),
    };
    if (changes.isEmpty) return Navigator.of(context).pop();

    setState(() {
      _saving = true;
      _error = null;
    });
    final product = widget.product;
    try {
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
          _error = 'Could not save: $error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      currentPath: '/products',
      eyebrow: widget.product.productCode,
      title: 'Edit product',
      showBack: true,
      showWarehouse: false,
      bottomBar: FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Saving…' : 'Save changes'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_error != null) ...[
              BannerCard(tone: AppTone.danger, icon: Icons.error_outline_rounded, title: _error!),
              const SizedBox(height: 12),
            ],
            _field('productTitle', 'Title'),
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
            _field('productPriceWgst', 'Price (incl. GST)'),
            _field('productPriceWogst', 'Price (excl. GST)'),
            _field('productCost', 'Cost'),
            _field('productUOM', 'Unit'),
            _field('productReorderLevel', 'Reorder level'),
          ],
        ),
      ),
    );
  }
}
