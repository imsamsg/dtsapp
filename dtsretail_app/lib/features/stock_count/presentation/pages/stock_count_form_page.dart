import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/services/barcode_scanner_service.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../../authentication/domain/entities/auth_session.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../product/domain/entities/product.dart';
import '../../../product/presentation/pages/product_picker_page.dart';
import '../../../product/presentation/providers/product_providers.dart';
import '../../domain/entities/stock_count_line.dart';
import '../providers/stock_count_providers.dart';
import '../../../../shared/warehouse/warehouse_providers.dart';
import '../widgets/barcode_scan_line_entry.dart';

class StockCountFormPage extends ConsumerStatefulWidget {
  const StockCountFormPage({super.key, this.companyId, this.branchId, this.stockcntId, this.whseCode});

  final String? companyId;
  final String? branchId;
  final String? stockcntId;

  /// The warehouse code for a NEW count, supplied by [WarehousePickerSheet]
  /// via the route's query parameter. Ignored when editing — an existing
  /// count's warehouse comes from the loaded record instead. Read-only in
  /// both cases; see [_warehouseCode].
  final String? whseCode;

  bool get isEditing => stockcntId != null;

  @override
  ConsumerState<StockCountFormPage> createState() => _StockCountFormPageState();
}

class _StockCountFormPageState extends ConsumerState<StockCountFormPage> {
  final _formKey = GlobalKey<FormState>();
  final List<StockCountLine> _lines = [];
  bool _isSaving = false;
  String? _errorMessage;

  // --- Editing-only state -------------------------------------------------
  //
  // The backend has no concurrency control on stock-count updates and always
  // forces the count's status back to OPEN on every update (see
  // UpdateStockCountUsecase / stock_count_mapper.dart from Task 11). Since
  // there is no server-side guard, this form is the only thing standing
  // between the user and silently corrupting a count that is no longer OPEN
  // (e.g. already CLOSED or POSTED). We therefore:
  //   1. Fetch the count's status directly from the usecase (bypassing
  //      stockCountDetailProvider's cache) when the form loads, so we never
  //      act on a stale value the detail page happened to have cached.
  //   2. Block editing entirely (no form, no Save) if it is not OPEN.
  //   3. Re-check immediately before submitting, to narrow (not eliminate —
  //      that needs a backend fix, out of scope for v1) the window in which
  //      another user could have closed/posted the count while this form
  //      was open.
  bool _loadingExisting = false;
  bool _blockedNotOpen = false;
  String? _existingStatus;
  String? _existingWhseCode;
  String? _loadErrorMessage;

  /// The warehouse code that applies to this form: the existing record's
  /// warehouse when editing, otherwise the code the picker sheet supplied.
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
      final usecase = ref.read(getStockCountDetailUsecaseProvider);
      final existing = await usecase(
        companyId: widget.companyId!,
        branchId: widget.branchId!,
        stockcntId: widget.stockcntId!,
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
        _loadErrorMessage = 'Could not load stock count: $error';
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
          title: 'Count is locked',
          message: 'This count has already been ${_existingStatus ?? 'closed'} and can no longer be edited.',
        ),
      );
    }

    if (!widget.isEditing && widget.whseCode == null) {
      return _shell(
        EmptyResultsView(
          icon: Icons.warehouse_outlined,
          message: 'No warehouse was selected. Please start again from Stock Counts.',
          actions: [
            OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Go Back')),
          ],
        ),
      );
    }

    final warehousesAsync = ref.watch(warehousesProvider(session.companyId));
    final totalUnits = _lines.fold<double>(0, (sum, line) => sum + line.countQty);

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
              trailing: '${totalUnits.toStringAsFixed(totalUnits % 1 == 0 ? 0 : 1)} units',
            ),
            const SizedBox(height: 12),
            BarcodeScanLineEntry(
              lines: _lines,
              onScanPressed: () => _scanAndAddLine(session.companyId),
              onSearchPressed: () => _openProductPicker(session.companyId),
              onQtyChanged: (index, qty) => setState(() {
                final line = _lines[index];
                _lines[index] = StockCountLine(
                  productCode: line.productCode,
                  productTypeCode: line.productTypeCode,
                  productTitle: line.productTitle,
                  priceWithGst: line.priceWithGst,
                  cost: line.cost,
                  countQty: qty,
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
      currentPath: '/stock-counts',
      eyebrow: 'Stock count',
      title: widget.isEditing ? 'Edit Stock Count' : 'New Stock Count',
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

      _addOrMergeProduct(result.items.first);
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to look up product: $error');
    }
  }

  void _openProductPicker(String companyId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductPickerPage(companyId: companyId, onProductSelected: _addOrMergeProduct),
      ),
    );
  }

  /// A product is uniquely identified by (productTypeCode, productCode) —
  /// the same composite key `BarcodeScanLineEntry` uses for its list item
  /// `ValueKey`s. If this product is already in `_lines`, bump its qty
  /// instead of appending a second line: appending would create two
  /// `StockCountLine`s with an identical `ValueKey`, which Flutter's list
  /// reconciliation (used by the `Column` `BarcodeScanLineEntry` renders
  /// into) rejects as a duplicate sibling key. Merging also matches real
  /// usage — rescanning or re-picking the same item expects the qty to go
  /// up, not a second row for the same product. Shared by both the barcode
  /// scan path and the product picker's `onProductSelected` callback, so
  /// both drive identical behavior.
  void _addOrMergeProduct(Product product) {
    setState(() {
      _errorMessage = null;
      final existingIndex = _lines.indexWhere(
        (line) => line.productTypeCode == product.productTypeCode && line.productCode == product.productCode,
      );
      if (existingIndex != -1) {
        final existing = _lines[existingIndex];
        _lines[existingIndex] = StockCountLine(
          productCode: existing.productCode,
          productTypeCode: existing.productTypeCode,
          productTitle: existing.productTitle,
          priceWithGst: existing.priceWithGst,
          cost: existing.cost,
          countQty: existing.countQty + 1,
        );
      } else {
        _lines.add(StockCountLine(
          productCode: product.productCode,
          productTypeCode: product.productTypeCode,
          productTitle: product.productTitle,
          priceWithGst: product.priceWithGst,
          cost: product.cost,
          countQty: 1,
        ));
      }
    });
  }

  Future<void> _submit(AuthSession session) async {
    final formValid = _formKey.currentState?.validate() ?? true;
    if (!formValid) return;

    if (_lines.isEmpty) {
      setState(() => _errorMessage = 'Add at least one line to save this count.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      if (widget.isEditing) {
        final usecase = ref.read(getStockCountDetailUsecaseProvider);
        final current = await usecase(
          companyId: session.companyId,
          branchId: session.branchId,
          stockcntId: widget.stockcntId!,
        );
        if (!current.isOpen) {
          if (!mounted) return;
          setState(() {
            _blockedNotOpen = true;
            _existingStatus = current.status;
          });
          return;
        }

        await ref.read(updateStockCountUsecaseProvider)(
          companyId: session.companyId,
          branchId: session.branchId,
          stockcntId: widget.stockcntId!,
          cntType: 'CNT',
          whseCode: _warehouseCode!,
          lines: _lines,
          userId: session.loginId,
        );
      } else {
        await ref.read(createStockCountUsecaseProvider)(
          companyId: session.companyId,
          branchId: session.branchId,
          cntType: 'CNT',
          whseCode: _warehouseCode!,
          lines: _lines,
          userId: session.loginId,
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
