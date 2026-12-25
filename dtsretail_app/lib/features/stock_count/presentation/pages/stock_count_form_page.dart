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
import '../widgets/variance_badge.dart';
import '../widgets/variance_review_sheet.dart';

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

  /// Set once the count exists on the server, so a retry after a failed
  /// approval updates it instead of creating a second count.
  late String? _savedId = widget.stockcntId;

  /// Approved but stock not yet updated: saving now would reopen the count.
  bool _approved = false;
  Variance? _filter;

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
      _refreshOnHand(_lines);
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

    if (_blockedNotOpen) {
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
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              BannerCard(tone: AppTone.danger, icon: Icons.error_outline_rounded, title: _errorMessage!),
            ],
            const SizedBox(height: 20),
            SectionHeading(
              'Product lines (${_lines.length})',
              trailing: '${totalUnits.toStringAsFixed(totalUnits % 1 == 0 ? 0 : 1)} units',
            ),
            const SizedBox(height: 12),
            if (_lines.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                children: [
                  for (final (value, label) in const [
                    (null, 'All'),
                    (Variance.short, 'Short'),
                    (Variance.excess, 'Excess'),
                    (Variance.match, 'Match'),
                  ])
                    ChoiceChip(
                      label: Text(
                        '$label ${value == null ? _lines.length : _lines.where((l) => varianceOf(l) == value).length}',
                      ),
                      selected: _filter == value,
                      onSelected: (_) => setState(() => _filter = value),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            IgnorePointer(
              ignoring: _approved,
              child: BarcodeScanLineEntry(
                lines: _lines,
                isVisible: _filter == null ? null : (line) => varianceOf(line) == _filter,
                onScanPressed: () => _scanAndAddLine(session.companyId),
                onSearchPressed: () => _openProductPicker(session.companyId),
                onQtyChanged: (index, qty) => setState(() => _lines[index] = _lines[index].copyWith(countQty: qty)),
                onRemove: (index) => setState(() => _lines.removeAt(index)),
              ),
            ),
          ],
        ),
      ),
      bottomBar: _isSaving
          ? const Center(heightFactor: 1.5, child: CircularProgressIndicator())
          : _approved
          ? FilledButton(onPressed: () => _updateStock(session), child: const Text('Update stock'))
          : Row(
              children: [
                Expanded(child: OutlinedButton(onPressed: () => _submit(session), child: const Text('Save'))),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(onPressed: () => _reviewVariance(session), child: const Text('Review variance')),
                ),
              ],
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
        _lines[existingIndex] = existing.copyWith(countQty: existing.countQty + 1);
      } else {
        final line = StockCountLine(
          productCode: product.productCode,
          productTypeCode: product.productTypeCode,
          productTitle: product.productTitle,
          priceWithGst: product.priceWithGst,
          cost: product.cost,
          countQty: 1,
        );
        _lines.add(line);
        _refreshOnHand([line]);
      }
    });
  }

  /// Reads current system stock for [targets]. Returns false if any read failed.
  Future<bool> _refreshOnHand(List<StockCountLine> targets) async {
    final authState = ref.read(authStateProvider);
    final warehouse = _warehouseCode;
    if (authState is! AuthAuthenticated || warehouse == null) return false;
    final lookup = ref.read(stockOnHandProvider);
    var ok = true;
    await Future.wait([
      for (final target in List.of(targets))
        () async {
          try {
            final onHand = await lookup(
              companyId: authState.session.companyId,
              branchId: authState.session.branchId,
              warehouseCode: warehouse,
              productTypeCode: target.productTypeCode,
              productCode: target.productCode,
            );
            if (!mounted) return;
            // Match by product: the list can change while the read is in flight.
            final i = _lines.indexWhere(
              (l) => l.productTypeCode == target.productTypeCode && l.productCode == target.productCode,
            );
            if (i != -1) setState(() => _lines[i] = _lines[i].copyWith(compQty: onHand));
          } catch (_) {
            ok = false;
          }
        }(),
    ]);
    return ok;
  }

  Future<void> _reviewVariance(AuthSession session) async {
    if (_lines.isEmpty) {
      setState(() => _errorMessage = 'Add at least one line to save this count.');
      return;
    }
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    // Re-read so sales made during the count are not reported as variance.
    final ok = await _refreshOnHand(_lines);
    if (!mounted) return;
    setState(() {
      _isSaving = false;
      if (!ok) _errorMessage = 'Could not read current stock. Check your connection and try again.';
    });
    if (!ok) return;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => VarianceReviewSheet(lines: List.of(_lines), warehouse: _warehouseCode!),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isSaving = true);
    try {
      if (!await _persist(session)) return;
      await ref.read(stockCountRepositoryProvider).approve(
        companyId: session.companyId,
        branchId: session.branchId,
        stockcntId: _savedId!,
        userId: session.loginId,
      );
      if (mounted) setState(() => _approved = true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorMessage = _savedId == null ? 'Failed to save: $error' : 'Saved as $_savedId, not approved: $error';
        });
      }
      return;
    }
    if (mounted) await _updateStock(session);
  }

  Future<void> _updateStock(AuthSession session) async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await ref.read(stockCountRepositoryProvider).postStock(
        companyId: session.companyId,
        branchId: session.branchId,
        stockcntId: _savedId!,
        userId: session.loginId,
      );
      _finish('Stock updated from $_savedId');
    } catch (error) {
      if (mounted) setState(() => _errorMessage = 'Approved, but stock was not updated: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _finish(String message) {
    ref.invalidate(stockCountSearchProvider);
    ref.invalidate(stockCountDetailProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    Navigator.of(context).pop();
  }

  /// Creates or updates the count. False when it is no longer editable.
  Future<bool> _persist(AuthSession session) async {
    if (_savedId != null) {
      final current = await ref.read(getStockCountDetailUsecaseProvider)(
        companyId: session.companyId,
        branchId: session.branchId,
        stockcntId: _savedId!,
      );
      if (!current.isOpen) {
        if (mounted) {
          setState(() {
            _blockedNotOpen = true;
            _existingStatus = current.status;
            _existingWhseCode ??= current.whseCode;
            _isSaving = false;
          });
        }
        return false;
      }
      await ref.read(updateStockCountUsecaseProvider)(
        companyId: session.companyId,
        branchId: session.branchId,
        stockcntId: _savedId!,
        cntType: 'CNT',
        whseCode: _warehouseCode!,
        lines: _lines,
        userId: session.loginId,
      );
    } else {
      final created = await ref.read(createStockCountUsecaseProvider)(
        companyId: session.companyId,
        branchId: session.branchId,
        cntType: 'CNT',
        whseCode: _warehouseCode!,
        lines: _lines,
        userId: session.loginId,
      );
      _savedId = created.stockcntId;
    }
    return true;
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
      if (await _persist(session)) _finish('Count saved');
    } catch (error) {
      if (mounted) setState(() => _errorMessage = 'Failed to save: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
