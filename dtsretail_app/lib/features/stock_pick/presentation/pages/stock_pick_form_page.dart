// lib/features/stock_pick/presentation/pages/stock_pick_form_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/barcode_scanner_service.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/empty_results_view.dart';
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
      return _shell(const Center(child: CircularProgressIndicator()));
    }

    if (widget.isEditing && _loadErrorMessage != null) {
      return _shell(AppErrorView(message: _loadErrorMessage!, onRetry: _loadExisting));
    }

    if (widget.isEditing && _blockedNotOpen) {
      return _shell(
        EmptyResultsView(
          icon: Icons.lock_outline_rounded,
          tone: AppTone.warning,
          title: 'Pick is locked',
          message: 'This pick has already been ${_existingStatus ?? 'closed'} and can no longer be edited.',
        ),
      );
    }

    if (!widget.isEditing && widget.whseCode == null) {
      return _shell(
        EmptyResultsView(
          icon: Icons.warehouse_outlined,
          message: 'No warehouse was selected. Please start again from Stock Picks.',
          actions: [
            OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Go Back')),
          ],
        ),
      );
    }

    final warehousesAsync = ref.watch(warehousesProvider(session.companyId));
    final totalQty = _lines.fold<double>(0, (sum, line) => sum + line.qty);

    return _shell(
      Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            warehousesAsync.when(
              data: (warehouses) {
                final code = _warehouseCode;
                final match = warehouses.where((w) => w.code == code);
                final label = match.isNotEmpty ? '${match.first.code} · ${match.first.description}' : (code ?? '');
                return AppCard(
                  child: Row(
                    children: [
                      Icon(Icons.warehouse_outlined, color: context.tokens.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Warehouse', style: TextStyle(color: context.tokens.muted, fontSize: 12)),
                            const SizedBox(height: 2),
                            Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => Text('Could not load warehouse info: $error'),
            ),
            const SizedBox(height: 20),
            SectionHeading(
              'Product lines (${_lines.length})',
              trailing: '${totalQty.toStringAsFixed(totalQty % 1 == 0 ? 0 : 1)} units',
            ),
            const SizedBox(height: 12),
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
              BannerCard(tone: AppTone.danger, icon: Icons.error_outline_rounded, title: _errorMessage!),
            ],
          ],
        ),
      ),
      bottomBar: FilledButton(
        onPressed: _isSaving ? null : () => _submit(session),
        child: _isSaving
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : const Text('Save'),
      ),
    );
  }

  Widget _shell(Widget body, {Widget? bottomBar}) {
    return AppPageScaffold(
      currentPath: '/stock-picks',
      eyebrow: 'Stock pick',
      title: widget.isEditing ? 'Edit Stock Pick' : 'New Stock Pick',
      showBack: true,
      bottomBar: bottomBar,
      body: body,
    );
  }

  Future<void> _scanAndAddLine(String companyId) async {
    final scanner = ref.read(barcodeScannerServiceProvider);
    final barcode = await scanner.scan(context);
    if (barcode == null) return;

    try {
      final product = await ref.read(findProductByBarcodeUsecaseProvider)(companyId: companyId, barcode: barcode);
      if (!mounted) return;
      if (product == null) {
        setState(() => _errorMessage = 'No product found for barcode $barcode');
        return;
      }

      _addOrMergeLine(product);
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
    // Outlives this page, so the refresh still happens if the user leaves mid-save.
    final container = ProviderScope.containerOf(context, listen: false);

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
      container.invalidate(stockPickSearchProvider);
      container.invalidate(stockPickDetailProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) setState(() => _errorMessage = 'Failed to save: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
