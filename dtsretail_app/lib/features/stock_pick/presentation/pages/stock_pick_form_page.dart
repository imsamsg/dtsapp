// lib/features/stock_pick/presentation/pages/stock_pick_form_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/barcode_scanner_service.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/warehouse/warehouse_providers.dart';
import '../../../authentication/domain/entities/auth_session.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../product/domain/entities/product.dart';
import '../../../product/presentation/pages/product_picker_page.dart';
import '../../../product/presentation/providers/product_providers.dart';
import '../../domain/entities/stock_pick_line.dart';
import '../providers/stock_pick_providers.dart';
import '../widgets/stock_pick_line_entry.dart';

class StockPickFormPage extends ConsumerStatefulWidget {
  const StockPickFormPage({super.key, this.companyId, this.branchId, this.stockPickId, this.whseCode});

  final String? companyId;
  final String? branchId;
  final String? stockPickId;

  /// The warehouse code for a NEW pick, supplied by `WarehousePickerSheet`
  /// via the route's query parameter. Ignored when editing — an existing
  /// pick's warehouse comes from the loaded record instead.
  final String? whseCode;

  bool get isEditing => stockPickId != null;

  @override
  ConsumerState<StockPickFormPage> createState() => _StockPickFormPageState();
}

class _StockPickFormPageState extends ConsumerState<StockPickFormPage> {
  final _formKey = GlobalKey<FormState>();
  final List<StockPickLine> _lines = [];
  bool _isSaving = false;
  String? _errorMessage;

  bool _loadingExisting = false;
  bool _blockedNotOpen = false;
  String? _existingStatus;
  String? _existingWhseCode;
  String? _loadErrorMessage;

  String? get _warehouseCode => widget.isEditing ? _existingWhseCode : widget.whseCode;

  @override
  void initState() {
    super.initState();
    if (widget.isEditing) {
      _loadingExisting = true;
      Future.microtask(_loadExisting);
    }
  }

  Future<void> _loadExisting() async {
    setState(() {
      _loadingExisting = true;
      _loadErrorMessage = null;
    });
    try {
      final usecase = ref.read(getStockPickDetailUsecaseProvider);
      final existing = await usecase(
        companyId: widget.companyId!,
        branchId: widget.branchId!,
        stockPickId: widget.stockPickId!,
      );
      if (!mounted) return;

      if (!existing.isOpen) {
        setState(() {
          _blockedNotOpen = true;
          _existingStatus = existing.status;
          _loadingExisting = false;
        });
        return;
      }

      setState(() {
        _lines
          ..clear()
          ..addAll(existing.lines);
        _existingStatus = existing.status;
        _existingWhseCode = existing.whseCode;
        _loadingExisting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadErrorMessage = 'Could not load stock pick: $error';
        _loadingExisting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    if (authState is! AuthAuthenticated) return const SizedBox.shrink();
    final session = authState.session;

    if (widget.isEditing && _loadingExisting) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Stock Pick')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (widget.isEditing && _loadErrorMessage != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Stock Pick')),
        body: AppErrorView(message: _loadErrorMessage!, onRetry: _loadExisting),
      );
    }

    if (widget.isEditing && _blockedNotOpen) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Stock Pick')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock, size: 48, color: Theme.of(context).colorScheme.outline),
                const SizedBox(height: 16),
                Text(
                  'This pick has already been ${_existingStatus ?? 'closed'} and can no longer be edited.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!widget.isEditing && widget.whseCode == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('New Stock Pick')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.warehouse_outlined, size: 48, color: Theme.of(context).colorScheme.outline),
                const SizedBox(height: 16),
                Text(
                  'No warehouse was selected. Please start again from Stock Picks.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Go Back')),
              ],
            ),
          ),
        ),
      );
    }

    final warehousesAsync = ref.watch(warehousesProvider(session.companyId));

    return Scaffold(
      appBar: AppBar(title: Text(widget.isEditing ? 'Edit Stock Pick' : 'New Stock Pick')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            warehousesAsync.when(
              data: (warehouses) {
                final code = _warehouseCode;
                final match = warehouses.where((w) => w.code == code);
                final label = match.isNotEmpty ? '${match.first.code} · ${match.first.description}' : (code ?? '');
                return Text('Warehouse: $label', style: Theme.of(context).textTheme.titleMedium);
              },
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => Text('Could not load warehouse info: $error'),
            ),
            const SizedBox(height: 16),
            StockPickLineEntry(
              lines: _lines,
              onScanPressed: () => _scanAndAddLine(session.companyId),
              onSearchPressed: () => _openProductPicker(session.companyId),
              onQtyChanged: (index, qty) => setState(() {
                final line = _lines[index];
                _lines[index] = StockPickLine(
                  productCode: line.productCode,
                  productTypeCode: line.productTypeCode,
                  productTitle: line.productTitle,
                  priceWithGst: line.priceWithGst,
                  cost: line.cost,
                  qty: qty,
                );
              }),
              onRemove: (index) => setState(() => _lines.removeAt(index)),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(_errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _isSaving ? null : () => _submit(session),
              child: _isSaving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _scanAndAddLine(String companyId) async {
    final scanner = ref.read(barcodeScannerServiceProvider);
    final barcode = await scanner.scan(context);
    if (barcode == null) return;

    try {
      final result = await ref.read(searchProductsUsecaseProvider)(
        companyId: companyId,
        searchString: barcode,
        searchKey: 3,
        size: 1,
      );
      if (result.items.isEmpty) {
        setState(() => _errorMessage = 'No product found for barcode $barcode');
        return;
      }

      _addOrMergeLine(result.items.first);
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to look up product: $error');
    }
  }

  void _openProductPicker(String companyId) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProductPickerPage(companyId: companyId, onProductSelected: _addOrMergeLine)),
    );
  }

  void _addOrMergeLine(Product product) {
    setState(() {
      _errorMessage = null;
      final existingIndex = _lines.indexWhere(
        (line) => line.productTypeCode == product.productTypeCode && line.productCode == product.productCode,
      );
      if (existingIndex != -1) {
        final existing = _lines[existingIndex];
        _lines[existingIndex] = StockPickLine(
          productCode: existing.productCode,
          productTypeCode: existing.productTypeCode,
          productTitle: existing.productTitle,
          priceWithGst: existing.priceWithGst,
          cost: existing.cost,
          qty: existing.qty + 1,
        );
      } else {
        _lines.add(StockPickLine(
          productCode: product.productCode,
          productTypeCode: product.productTypeCode,
          productTitle: product.productTitle,
          priceWithGst: product.priceWithGst,
          cost: product.cost,
          qty: 1,
        ));
      }
    });
  }

  Future<void> _submit(AuthSession session) async {
    final formValid = _formKey.currentState?.validate() ?? true;
    if (!formValid) return;

    if (_lines.isEmpty) {
      setState(() => _errorMessage = 'Add at least one line to save this pick.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      if (widget.isEditing) {
        final usecase = ref.read(getStockPickDetailUsecaseProvider);
        final current = await usecase(
          companyId: session.companyId,
          branchId: session.branchId,
          stockPickId: widget.stockPickId!,
        );
        if (!current.isOpen) {
          if (!mounted) return;
          setState(() {
            _blockedNotOpen = true;
            _existingStatus = current.status;
          });
          return;
        }

        await ref.read(updateStockPickUsecaseProvider)(
          companyId: session.companyId,
          branchId: session.branchId,
          stockPickId: widget.stockPickId!,
          whseCode: _warehouseCode!,
          lines: _lines,
        );
      } else {
        await ref.read(createStockPickUsecaseProvider)(
          companyId: session.companyId,
          branchId: session.branchId,
          whseCode: _warehouseCode!,
          lines: _lines,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      setState(() => _errorMessage = 'Failed to save: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
