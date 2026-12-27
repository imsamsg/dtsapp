// lib/features/stock_pick/presentation/pages/stock_pick_form_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/barcode_scanner_service.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../../../shared/widgets/line_entry_card.dart';
import '../../../../shared/widgets/panel_columns.dart';
import '../../../../shared/warehouse/warehouse_providers.dart';
import '../../../authentication/domain/entities/auth_session.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../pos_shift/presentation/shift_format.dart';
import '../../../product/domain/entities/product.dart';
import '../../../product/presentation/pages/product_picker_page.dart';
import '../../../product/presentation/providers/product_providers.dart';
import '../../domain/entities/stock_pick_line.dart';
import '../providers/stock_pick_providers.dart';
import '../widgets/stock_pick_line_card.dart';
import '../widgets/stock_pick_totals_panel.dart';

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
  final _scrollController = ScrollController();
  final _filterController = TextEditingController();

  /// Oldest first, which is the order they are saved in. Shown newest first.
  final List<StockPickLine> _lines = [];

  /// The item added last, outlined in the list. Null until one is added.
  StockPickLine? _latest;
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

  @override
  void dispose() {
    _scrollController.dispose();
    _filterController.dispose();
    super.dispose();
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

    final shown = _shownIndexes();
    return _shell(
      Form(
        key: _formKey,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(_sidePadding, 10, _sidePadding, 0),
              child: StockPickTotalsPanel(warehouse: _warehouseLabel(session.companyId), lines: _lines),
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
                header: _listHeader(session.companyId, shown.length),
                itemCount: shown.length,
                itemBuilder: (_, position) {
                  final line = _lines[shown[position]];
                  return StockPickLineCard(
                    line: line,
                    isLatest: _isSame(line, _latest),
                    onQtyChanged: (qty) => _changeQty(line, qty),
                    onRemove: () => _removeLine(line),
                  );
                },
              ),
            ),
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

  static const _sidePadding = 12.0;

  /// Where the toast sits: just above the Save bar.
  static const _toastBottom = 80.0;

  String _warehouseLabel(String companyId) {
    final code = _warehouseCode ?? '';
    final warehouses = ref.watch(warehousesProvider(companyId)).asData?.value ?? const [];
    final match = warehouses.where((w) => w.code == code);
    return match.isEmpty ? code : '${match.first.code} · ${match.first.description}';
  }

  Widget _listHeader(String companyId, int shownCount) {
    final t = context.tokens;
    final filtering = _filter.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AddItemButtons(
          onScanPressed: () => _scanAndAddLine(companyId),
          onSearchPressed: () => _openProductPicker(companyId),
        ),
        const SizedBox(height: 10),
        if (_lines.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: EmptyResultsView(message: 'No items yet. Scan a barcode or search for a product to add one.'),
          )
        else ...[
          AppSearchField(
            fieldKey: const Key('filter_items'),
            controller: _filterController,
            hint: 'Find in added items',
            onChanged: (_) => setState(() {}),
            onClear: filtering ? () => setState(_filterController.clear) : null,
          ),
          const SizedBox(height: 8),
          Text(
            !filtering
                ? 'Newest first · swipe left to remove'
                : shownCount == 0
                ? 'No added item matches "${_filterController.text.trim()}"'
                : '$shownCount of ${_lines.length} items',
            style: TextStyle(color: t.muted, fontSize: 12),
          ),
        ],
      ],
    );
  }

  String get _filter => _filterController.text.trim().toLowerCase();

  /// Places in [_lines] to show, newest first.
  List<int> _shownIndexes() {
    final filter = _filter;
    return [
      for (var index = _lines.length - 1; index >= 0; index--)
        if ([_lines[index].productTitle, _lines[index].productCode, _lines[index].barcode]
            .any((text) => text.toLowerCase().contains(filter)))
          index,
    ];
  }

  static bool _isSame(StockPickLine line, StockPickLine? other) =>
      other != null && line.isProduct(other.productTypeCode, other.productCode);

  void _changeQty(StockPickLine line, double qty) {
    final index = _lines.indexOf(line);
    if (index != -1) setState(() => _lines[index] = _lines[index].withQty(qty));
  }

  void _removeLine(StockPickLine line) {
    final index = _lines.indexOf(line);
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
        // Scanned again in the meantime: the new line stands.
        if (!mounted || _lines.any((other) => _isSame(other, removed))) return;
        setState(() => _lines.insert(index.clamp(0, _lines.length), removed));
      },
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

      final line = _addOrMergeLine(product);
      showAppToast(
        context,
        title: line.qty == 1 ? 'Item added' : 'Item added · qty ${formatQuantity(line.qty)}',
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
      MaterialPageRoute(builder: (_) => ProductPickerPage(companyId: companyId, onProductSelected: _addOrMergeLine)),
    );
  }

  /// Adds one of [product]. The line moves to the top of the list, also when
  /// the product was already there.
  StockPickLine _addOrMergeLine(Product product) {
    final existingIndex = _lines.indexWhere(
      (line) => line.isProduct(product.productTypeCode, product.productCode),
    );
    final existing = existingIndex == -1 ? null : _lines[existingIndex];
    final line = existing?.withQty(existing.qty + 1) ??
        StockPickLine(
          productCode: product.productCode,
          productTypeCode: product.productTypeCode,
          productTitle: product.productTitle,
          priceWithGst: product.priceWithGst,
          priceWithoutGst: product.priceWithoutGst,
          barcode: product.productBarcode,
          cost: product.cost,
          qty: 1,
        );
    setState(() {
      _errorMessage = null;
      if (existing != null) _lines.removeAt(existingIndex);
      _lines.add(line);
      _latest = line;
      // Otherwise the new item could be hidden.
      _filterController.clear();
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    return line;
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
