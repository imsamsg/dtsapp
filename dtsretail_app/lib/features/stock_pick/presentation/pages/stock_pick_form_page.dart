// lib/features/stock_pick/presentation/pages/stock_pick_form_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/voice/voice_command.dart';
import '../../../../core/voice/voice_context.dart';
import '../../../../core/widgets/scanned_items_panel.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../../../shared/widgets/added_items.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../../shared/widgets/totals_panel.dart';
import '../../../../shared/warehouse/current_warehouse.dart';
import '../../../../shared/warehouse/warehouse_providers.dart';
import '../../../authentication/domain/entities/auth_session.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../pos_shift/presentation/shift_format.dart';
import '../../../product/domain/entities/product.dart';
import '../../../product/presentation/product_entry.dart';
import '../../domain/entities/stock_pick.dart';
import '../../domain/entities/stock_pick_line.dart';
import '../providers/stock_pick_providers.dart';
import '../widgets/stock_pick_line_card.dart';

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

class _StockPickFormPageState extends ConsumerState<StockPickFormPage> with ProductEntry {
  final _scrollController = ScrollController();

  /// Oldest first, which is the order they are saved in. Shown newest first.
  final List<StockPickLine> _lines = [];

  /// The item added last, tinted in the list. Null until one is added.
  StockPickLine? _latest;
  bool _isSaving = false;
  VoidCallback? _undoVoice;
  String? _errorMessage;

  bool _loadingExisting = false;
  bool _blockedNotOpen = false;
  String? _existingStatus;
  String? _existingWhseCode;
  String? _loadErrorMessage;

  /// Set once a new pick is saved, after which the page edits that pick.
  String? _savedId;
  String? _savedCompanyId;
  String? _savedBranchId;

  String? get _pickId => widget.stockPickId ?? _savedId;
  bool get _isEditing => _pickId != null;

  String? get _warehouseCode => _isEditing ? _existingWhseCode : widget.whseCode;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _loadingExisting = true;
      Future.microtask(_loadExisting);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// [quiet] keeps the items on screen, for the reload after a save.
  Future<void> _loadExisting({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        _loadingExisting = true;
        _loadErrorMessage = null;
      });
    }
    try {
      final usecase = ref.read(getStockPickDetailUsecaseProvider);
      final existing = await usecase(
        companyId: (widget.companyId ?? _savedCompanyId)!,
        branchId: (widget.branchId ?? _savedBranchId)!,
        stockPickId: _pickId!,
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

      // The server does not send pictures; keep the ones already shown.
      final images = {for (final line in _lines) '${line.productTypeCode}_${line.productCode}': line.imageUrl};
      setState(() {
        _lines
          ..clear()
          ..addAll(
            existing.lines.map(
              (line) => line.withImage(line.imageUrl ?? images['${line.productTypeCode}_${line.productCode}']),
            ),
          );
        _existingStatus = existing.status;
        _existingWhseCode = existing.whseCode;
        _loadingExisting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (quiet) {
          _errorMessage = 'Saved, but could not reload the pick: $error';
        } else {
          _loadErrorMessage = 'Could not load stock pick: $error';
        }
        _loadingExisting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    if (authState is! AuthAuthenticated) return const SizedBox.shrink();
    final session = authState.session;

    if (_isEditing && _loadingExisting) {
      return _shell(const Center(child: CircularProgressIndicator()));
    }

    if (_isEditing && _loadErrorMessage != null) {
      return _shell(AppErrorView(message: _loadErrorMessage!, onRetry: _loadExisting));
    }

    if (_isEditing && _blockedNotOpen) {
      return _shell(
        EmptyResultsView(
          icon: Icons.lock_outline_rounded,
          tone: AppTone.warning,
          title: 'Pick is locked',
          message: 'This pick has already been ${_existingStatus ?? 'closed'} and can no longer be edited.',
        ),
      );
    }

    if (!_isEditing && widget.whseCode == null) {
      return _shell(
        EmptyResultsView(
          icon: Icons.warehouse_outlined,
          message: 'No warehouse was selected. Please start again from Stock Picks.',
          actions: [OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Go Back'))],
        ),
      );
    }

    final shown = _shownLines();
    final totalQty = _lines.fold<double>(0, (sum, line) => sum + line.qty);
    final totalPrice = _lines.fold<double>(0, (sum, line) => sum + line.total);
    return _shell(
      subtitle: '${_pickId ?? 'New'} · ${_warehouseLabel(session.companyId)}',
      status: const StatusPill(label: 'Open', tone: AppTone.info),
      Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: TotalsPanel(
              totals: [
                (
                  key: const Key('total_items'),
                  label: 'Items',
                  value: '${_lines.length}',
                  icon: Icons.format_list_bulleted_rounded,
                ),
                (
                  key: const Key('total_qty'),
                  label: 'Quantity',
                  value: formatQuantity(totalQty),
                  icon: Icons.inventory_2_outlined,
                ),
                (
                  key: const Key('total_price'),
                  label: 'Value',
                  value: formatMoney(totalPrice),
                  icon: Icons.payments_outlined,
                ),
              ],
            ),
          ),
          if (_errorMessage case final message?)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: BannerCard(tone: AppTone.danger, icon: Icons.error_outline_rounded, title: message),
            ),
          Expanded(
            child: GroupedListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
              header: AddedItemsHeader(
                controller: entryController,
                onChanged: () => setState(() {}),
                onSubmitted: (_) => submitEntry(session.companyId, hasMatches: shown.isNotEmpty),
                onScan: () => scanProducts(session.companyId),
                onFindProducts: () => findProducts(session.companyId),
                shownCount: shown.length,
                totalCount: _lines.length,
              ),
              heading: StockPickLineCard.heading,
              itemCount: shown.length,
              itemBuilder: (_, position, place) {
                final line = shown[position];
                return StockPickLineCard(
                  key: ValueKey('${line.productTypeCode}_${line.productCode}'),
                  line: line,
                  companyId: session.companyId,
                  place: place,
                  isLatest: _isSame(line, _latest),
                  onQtyChanged: (qty) => _changeQty(line, qty),
                  onRemove: () => _removeLine(line),
                );
              },
              footer: shown.isEmpty ? null : const AddedItemsHint(),
            ),
          ),
        ],
      ),
      bottomBar: BottomActions(
        children: [
          FilledButton(
            onPressed: _isSaving || _lines.isEmpty ? null : () => _submit(session),
            child: _isSaving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save pick'),
          ),
        ],
      ),
    );
  }

  String _warehouseLabel(String companyId) {
    final code = _warehouseCode ?? '';
    final warehouses = ref.watch(warehousesProvider(companyId)).asData?.value ?? const [];
    final match = warehouses.where((w) => w.code == code);
    return match.isEmpty ? code : '${match.first.code} · ${match.first.description}';
  }

  /// The lines that pass the search, newest first.
  List<StockPickLine> _shownLines() => [
    for (final line in _lines.reversed)
      if (matchesItemSearch(entryController.text, [line.productTitle, line.productCode, line.barcode])) line,
  ];

  static bool _isSame(StockPickLine line, StockPickLine? other) =>
      other != null && line.isProduct(other.productTypeCode, other.productCode);

  // Matched by product: the camera page holds on to a line while it changes.
  int _indexOf(StockPickLine line) => _lines.indexWhere((other) => _isSame(other, line));

  void _changeQty(StockPickLine line, double qty) {
    final index = _indexOf(line);
    if (index != -1) setState(() => _lines[index] = _lines[index].withQty(qty));
  }

  void _removeLine(StockPickLine line) {
    final index = _indexOf(line);
    if (index == -1) return;
    final removed = _lines[index];
    setState(() => _lines.removeAt(index));
    void restore() {
      if (_undoVoice == restore) _undoVoice = null;
      // Scanned again in the meantime: the new line stands.
      if (!mounted || _indexOf(removed) != -1) return;
      setState(() => _lines.insert(index.clamp(0, _lines.length), removed));
    }

    _undoVoice = restore;
    showAppToast(
      context,
      icon: Icons.delete_outline_rounded,
      title: 'Item removed',
      message: removed.productTitle,
      bottom: ProductEntry.toastBottom,
      onUndo: restore,
    );
  }

  Widget _shell(Widget body, {String? subtitle, Widget? status, Widget? bottomBar}) {
    return VoiceContextScope(handler: _handleVoice, child: AppPageScaffold(
      currentPath: '/stock-picks',
      title: 'Stock pick',
      subtitle: subtitle ?? _pickId ?? 'New',
      status: status,
      showBack: true,
      showBottomNav: false,
      bottomBar: bottomBar,
      body: body,
    ));
  }


  Future<String> _handleVoice(VoiceCommand command, VoiceGuard valid) async {
    final auth = ref.read(authStateProvider);
    if (auth is! AuthAuthenticated) return 'Please sign in.';
    final session = auth.session;
    bool ready() {
      if (!mounted || !valid() || _isSaving || _loadingExisting || _blockedNotOpen ||
          _loadErrorMessage != null || _warehouseCode == null) return false;
      final current = ref.read(authStateProvider);
      return current is AuthAuthenticated &&
          current.session.loginId == session.loginId &&
          current.session.companyId == session.companyId &&
          current.session.branchId == session.branchId &&
          (!widget.isEditing || (widget.companyId == session.companyId && widget.branchId == session.branchId));
    }
    if (!ready()) return 'This document is not editable.';
    if (command.intent == VoiceIntent.undo) {
      final undo = _undoVoice;
      _undoVoice = null;
      if (undo == null) return 'Nothing to undo.';
      undo();
      return 'Undo requested. Review the item grid.';
    }
    if (command.intent == VoiceIntent.save) {
      if (_lines.isEmpty) return 'Add items before saving.';
      final expected = List.of(_lines);
      if (!await confirmVoiceAction(context, 'Save this document?',
          'Save ${expected.length} items using the existing save function.') || !ready()) return 'Save cancelled.';
      if (expected.length != _lines.length || !expected.asMap().entries.every((entry) => identical(entry.value, _lines[entry.key]))) {
        return 'Items changed. Please review and confirm again.';
      }
      await _submit(session);
      return 'Save request finished. Check the document status.';
    }

    return handleVoiceLines<StockPickLine>(
      context: context, ref: ref, command: command, valid: ready, companyId: session.companyId,
      lines: () => _lines, title: (line) => line.productTitle,
      code: (line) => line.productCode, barcode: (line) => line.barcode,
      identity: (line) => '${line.productTypeCode}/${line.productCode}',
      quantity: (line) => line.qty, changeQty: _changeQty, remove: _removeLine,
      add: (product, quantity) => _addOrMergeLine(product, quantity: quantity),
      rememberUndo: (undo) => _undoVoice = undo,
    );
  }

  @override
  String get scanTitle => 'Scan to pick';

  @override
  Iterable<String> get addedBarcodes => _lines.map((line) => line.barcode);

  @override
  void showEntryProblem(String message) => setState(() => _errorMessage = message);

  @override
  ScannedItem addProduct(Product product) => _scanned(_addOrMergeLine(product));

  ScannedItem _scanned(StockPickLine line) => ScannedItem(
    id: '${line.productTypeCode}_${line.productCode}',
    title: line.productTitle.isEmpty ? line.productCode : line.productTitle,
    detail: '${formatMoney(line.priceWithGst)} · ${line.productCode}',
    qty: line.qty,
    setQty: (qty) {
      _changeQty(line, qty);
      return _scanned(line.withQty(qty));
    },
  );

  /// Adds one of [product]. The line moves to the top of the list, also when
  /// the product was already there.
  StockPickLine _addOrMergeLine(Product product, {double quantity = 1}) {
    final existingIndex = _lines.indexWhere((line) => line.isProduct(product.productTypeCode, product.productCode));
    final existing = existingIndex == -1 ? null : _lines[existingIndex];
    final line =
        existing?.withQty(existing.qty + quantity) ??
        StockPickLine(
          productCode: product.productCode,
          productTypeCode: product.productTypeCode,
          productTitle: product.productTitle,
          priceWithGst: product.priceWithGst,
          priceWithoutGst: product.priceWithoutGst,
          barcode: product.productBarcode,
          imageUrl: product.imageUrl,
          cost: product.cost,
          qty: quantity,
        );
    setState(() {
      _errorMessage = null;
      if (existing != null) _lines.removeAt(existingIndex);
      _lines.add(line);
      _latest = line;
      // Otherwise the new item could be hidden.
      entryController.clear();
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    return line;
  }

  /// Stays on the pick, which now has its number, and reloads its items so
  /// a later save updates them. The list shows it on top when the user goes back.
  Future<void> _afterSave(StockPick saved, AuthSession session) async {
    ref.read(stockPickTabProvider.notifier).state = 0;
    final warehouse = ref.read(currentWarehouseProvider.notifier);
    if (warehouse.state != null) warehouse.state = saved.whseCode;
    showAppToast(
      context,
      title: 'Pick ${saved.stockPickId} saved',
      message:
          '${saved.totalItems} ${saved.totalItems == 1 ? 'item' : 'items'} · Qty ${formatQuantity(saved.totalQty)}',
    );
    setState(() {
      _savedId ??= saved.stockPickId;
      _savedCompanyId ??= session.companyId;
      _savedBranchId ??= session.branchId;
      _existingWhseCode = saved.whseCode.isEmpty ? _warehouseCode : saved.whseCode;
      _latest = null;
    });
    await _loadExisting(quiet: true);
  }

  Future<void> _submit(AuthSession session) async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    // Outlives this page, so the refresh still happens if the user leaves mid-save.
    final container = ProviderScope.containerOf(context, listen: false);

    try {
      final StockPick saved;
      if (_isEditing) {
        final usecase = ref.read(getStockPickDetailUsecaseProvider);
        final current = await usecase(companyId: session.companyId, branchId: session.branchId, stockPickId: _pickId!);
        if (!current.isOpen) {
          if (!mounted) return;
          setState(() {
            _blockedNotOpen = true;
            _existingStatus = current.status;
          });
          return;
        }

        saved = await ref.read(updateStockPickUsecaseProvider)(
          companyId: session.companyId,
          branchId: session.branchId,
          stockPickId: _pickId!,
          whseCode: _warehouseCode!,
          lines: List.of(_lines),
        );
      } else {
        saved = await ref.read(createStockPickUsecaseProvider)(
          companyId: session.companyId,
          branchId: session.branchId,
          whseCode: _warehouseCode!,
          lines: List.of(_lines),
        );
      }
      container.invalidate(stockPickSearchProvider);
      container.invalidate(stockPickDetailProvider);
      if (mounted) await _afterSave(saved, session);
    } catch (error) {
      if (mounted) setState(() => _errorMessage = 'Failed to save: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
