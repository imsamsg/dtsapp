import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/barcode_scanner_service.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/added_items.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../../../shared/widgets/totals_panel.dart';
import '../../../authentication/domain/entities/auth_session.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../product/domain/entities/product.dart';
import '../../../product/presentation/pages/product_picker_page.dart';
import '../../../product/presentation/providers/product_providers.dart';
import '../../domain/entities/stock_count_line.dart';
import '../providers/stock_count_providers.dart';
import '../../../../shared/warehouse/warehouse_providers.dart';
import '../widgets/stock_count_line_card.dart';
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
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();

  /// Oldest first. Shown newest first.
  final List<StockCountLine> _lines = [];

  /// The item added last, outlined in the list. Null until one is added.
  StockCountLine? _latest;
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

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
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

    final shown = _shownLines();
    final counted = _lines.fold<double>(0, (sum, line) => sum + line.countQty);
    final variance = _lines.fold<double>(0, (sum, line) => sum + (line.variance ?? 0));

    return _shell(
      Form(
        key: _formKey,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(_sidePadding, 10, _sidePadding, 0),
              child: TotalsPanel(
                warehouse: _warehouseLabel(session.companyId),
                totals: [
                  (key: const Key('total_items'), label: 'Total items', value: '${_lines.length}'),
                  (key: const Key('total_counted'), label: 'Total counted', value: formatQty(counted)),
                  (
                    key: const Key('total_variance'),
                    label: 'Variance',
                    value: '${variance > 0 ? '+' : ''}${formatQty(variance)}',
                  ),
                ],
              ),
            ),
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(_sidePadding, 8, _sidePadding, 0),
                child: BannerCard(tone: AppTone.danger, icon: Icons.error_outline_rounded, title: _errorMessage!),
              ),
            Expanded(
              child: CardListView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(_sidePadding, 10, _sidePadding, 16),
                gap: 8,
                header: IgnorePointer(
                  ignoring: _approved || _isSaving,
                  child: AddedItemsHeader(
                    onScanPressed: () => _scanAndAddLine(session.companyId),
                    onSearchPressed: () => _openProductPicker(session.companyId),
                    searchController: _searchController,
                    onSearchChanged: () => setState(() {}),
                    shownCount: shown.length,
                    totalCount: _lines.length,
                    filters: _varianceChips(),
                  ),
                ),
                itemCount: shown.length,
                itemBuilder: (_, position) {
                  final line = shown[position];
                  return IgnorePointer(
                    ignoring: _approved || _isSaving,
                    child: StockCountLineCard(
                      line: line,
                      isLatest: _isSame(line, _latest),
                      onQtyChanged: (qty) => _changeQty(line, qty),
                      onRemove: () => _removeLine(line),
                    ),
                  );
                },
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

  static const _sidePadding = 12.0;

  /// Where the toast sits: just above the bottom buttons.
  static const _toastBottom = 80.0;

  String _warehouseLabel(String companyId) {
    final code = _warehouseCode ?? '';
    final warehouses = ref.watch(warehousesProvider(companyId)).asData?.value ?? const [];
    final match = warehouses.where((w) => w.code == code);
    return match.isEmpty ? code : '${match.first.code} · ${match.first.description}';
  }

  Widget _varianceChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (value, label) in const [
            (null, 'All'),
            (Variance.short, 'Short'),
            (Variance.excess, 'Excess'),
            (Variance.match, 'Match'),
          ])
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                showCheckmark: false,
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                label: Text(
                  '$label ${value == null ? _lines.length : _lines.where((l) => varianceOf(l) == value).length}',
                ),
                selected: _filter == value,
                onSelected: (_) => setState(() => _filter = value),
              ),
            ),
        ],
      ),
    );
  }

  /// The lines that pass the search and the variance filter, newest first.
  List<StockCountLine> _shownLines() => [
    for (final line in _lines.reversed)
      if ((_filter == null || varianceOf(line) == _filter) &&
          matchesItemSearch(_searchController.text, [line.productTitle, line.productCode, line.barcode]))
        line,
  ];

  static bool _isSame(StockCountLine line, StockCountLine? other) =>
      other != null && line.isProduct(other.productTypeCode, other.productCode);

  // Matched by product: a stock read can replace the line while it is on screen.
  int _indexOf(StockCountLine line) => _lines.indexWhere((other) => _isSame(other, line));

  void _changeQty(StockCountLine line, double qty) {
    final index = _indexOf(line);
    if (index != -1) setState(() => _lines[index] = _lines[index].copyWith(countQty: qty));
  }

  void _removeLine(StockCountLine line) {
    final index = _indexOf(line);
    if (index == -1) return;
    final removed = _lines[index];
    setState(() => _lines.removeAt(index));
    showAppToast(
      context,
      icon: Icons.delete_outline_rounded,
      title: 'Item removed',
      message: removed.productTitle,
      bottom: _toastBottom,
      onUndo: () {
        // Too late once the count is being saved. If the item was scanned
        // again in the meantime, the new line stands.
        if (!mounted || _isSaving || _approved || _indexOf(removed) != -1) return;
        setState(() => _lines.insert(index.clamp(0, _lines.length), removed));
        if (removed.compQty == null) _refreshOnHand([removed]);
      },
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
      final product = await ref.read(findProductByBarcodeUsecaseProvider)(companyId: companyId, barcode: barcode);
      if (!mounted) return;
      if (product == null) {
        setState(() => _errorMessage = 'No product found for barcode $barcode');
        return;
      }

      final line = _addOrMergeProduct(product);
      showAppToast(
        context,
        title: line.countQty == 1 ? 'Item added' : 'Item added · qty ${formatQty(line.countQty)}',
        message: line.productTitle,
        bottom: _toastBottom,
      );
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

  /// Counts one more of [product], from a scan or the product search. The line
  /// moves to the top of the list, also when the product was already there.
  StockCountLine _addOrMergeProduct(Product product) {
    final existingIndex = _lines.indexWhere(
      (line) => line.isProduct(product.productTypeCode, product.productCode),
    );
    final existing = existingIndex == -1 ? null : _lines[existingIndex];
    final line = existing?.copyWith(countQty: existing.countQty + 1) ??
        StockCountLine(
          productCode: product.productCode,
          productTypeCode: product.productTypeCode,
          productTitle: product.productTitle,
          priceWithGst: product.priceWithGst,
          cost: product.cost,
          countQty: 1,
          barcode: product.productBarcode,
        );
    setState(() {
      _errorMessage = null;
      if (existing != null) _lines.removeAt(existingIndex);
      _lines.add(line);
      _latest = line;
      // Otherwise the new item could be hidden.
      _searchController.clear();
      _filter = null;
    });
    if (existing == null) _refreshOnHand([line]);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    return line;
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
