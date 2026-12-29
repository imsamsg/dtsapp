import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/voice/voice_command.dart';
import '../../../../core/voice/voice_context.dart';
import '../../../../core/widgets/scanned_items_panel.dart';
import '../../../../shared/widgets/added_items.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/app_page_scaffold.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../../../shared/widgets/grouped_list.dart';
import '../../../../shared/widgets/totals_panel.dart';
import '../../../authentication/domain/entities/auth_session.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../product/domain/entities/product.dart';
import '../../../product/presentation/product_entry.dart';
import '../../domain/entities/stock_count_line.dart';
import '../providers/stock_count_providers.dart';
import '../../../../shared/warehouse/current_warehouse.dart';
import '../../../../shared/warehouse/warehouse_providers.dart';
import '../widgets/stock_count_line_card.dart';
import '../widgets/variance_badge.dart';
import '../widgets/variance_review_page.dart';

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

class _StockCountFormPageState extends ConsumerState<StockCountFormPage> with ProductEntry {
  final _scrollController = ScrollController();

  /// Oldest first. Shown newest first.
  final List<StockCountLine> _lines = [];

  /// The item added last, tinted in the list. Null until one is added.
  StockCountLine? _latest;
  bool _isSaving = false;
  VoidCallback? _undoVoice;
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
    final net = _lines.fold<double>(0, (sum, line) => sum + (line.variance ?? 0));
    final toCheck = _count(Variance.short) + _count(Variance.excess);
    final locked = _approved || _isSaving;

    return _shell(
      subtitle: '${_savedId ?? 'New'} · ${_warehouseLabel(session.companyId)}',
      status: const StatusPill(label: 'Open', tone: AppTone.info),
      Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: TotalsPanel(
              totals: [
                (key: const Key('total_items'), label: 'Items', value: '${_lines.length}', icon: Icons.format_list_bulleted_rounded),
                (key: const Key('total_counted'), label: 'Counted', value: formatQty(counted), icon: Icons.fact_check_outlined),
                (key: const Key('total_to_check'), label: 'To check', value: '$toCheck', icon: Icons.report_problem_outlined),
                (key: const Key('total_variance'), label: 'Net units', value: formatSignedQty(net), icon: Icons.compare_arrows_rounded),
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
              header: IgnorePointer(
                ignoring: locked,
                child: AddedItemsHeader(
                  controller: entryController,
                  onChanged: () => setState(() {}),
                  onSubmitted: (_) => submitEntry(session.companyId, hasMatches: shown.isNotEmpty),
                  onScan: () => scanProducts(session.companyId),
                  onFindProducts: () => findProducts(session.companyId),
                  shownCount: shown.length,
                  totalCount: _lines.length,
                  filters: SegmentedTabs(
                    labels: [
                      'All ${_lines.length}',
                      for (final (variance, label) in _filters.skip(1)) '$label ${_count(variance)}',
                    ],
                    selected: _filters.indexWhere((filter) => filter.$1 == _filter),
                    onChanged: (index) => setState(() => _filter = _filters[index].$1),
                  ),
                ),
              ),
              heading: StockCountLineCard.heading,
              itemCount: shown.length,
              itemBuilder: (_, position, place) {
                final line = shown[position];
                return IgnorePointer(
                  key: ValueKey('${line.productTypeCode}_${line.productCode}'),
                  ignoring: locked,
                  child: StockCountLineCard(
                    line: line,
                    place: place,
                    isLatest: _isSame(line, _latest),
                    onQtyChanged: (qty) => _changeQty(line, qty),
                    onRemove: () => _removeLine(line),
                  ),
                );
              },
              footer: shown.isEmpty ? null : const AddedItemsHint(),
            ),
          ),
        ],
      ),
      bottomBar: _isSaving
          ? const SizedBox(height: 48, child: Center(child: CircularProgressIndicator()))
          : _approved
          ? BottomActions(
              children: [FilledButton(onPressed: () => _updateStock(session), child: const Text('Update stock'))],
            )
          : BottomActions(
              children: [
                OutlinedButton(
                  onPressed: _lines.isEmpty ? null : () => _submit(session),
                  child: const Text('Save draft'),
                ),
                FilledButton(
                  onPressed: _lines.isEmpty ? null : () => _reviewVariance(session),
                  child: Text(toCheck == 0 ? 'Review' : 'Review $toCheck'),
                ),
              ],
            ),
    );
  }

  static const _filters = [
    (null, 'All'),
    (Variance.short, 'Short'),
    (Variance.excess, 'Excess'),
    (Variance.match, 'Match'),
  ];

  int _count(Variance? variance) => _lines.where((line) => varianceOf(line) == variance).length;

  String _warehouseLabel(String companyId) {
    final code = _warehouseCode ?? '';
    final warehouses = ref.watch(warehousesProvider(companyId)).asData?.value ?? const [];
    final match = warehouses.where((w) => w.code == code);
    return match.isEmpty ? code : '${match.first.code} · ${match.first.description}';
  }

  /// The lines that pass the search and the variance filter, newest first.
  List<StockCountLine> _shownLines() => [
    for (final line in _lines.reversed)
      if ((_filter == null || varianceOf(line) == _filter) &&
          matchesItemSearch(entryController.text, [line.productTitle, line.productCode, line.barcode]))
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
    void restore() {
      if (_undoVoice == restore) _undoVoice = null;
      // Too late once the count is being saved. If the item was scanned
      // again in the meantime, the new line stands.
      if (!mounted || _isSaving || _approved || _indexOf(removed) != -1) return;
      setState(() => _lines.insert(index.clamp(0, _lines.length), removed));
      if (removed.compQty == null) _refreshOnHand([removed]);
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
      currentPath: '/stock-counts',
      title: 'Stock count',
      subtitle: subtitle ?? widget.stockcntId ?? 'New',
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
          _loadErrorMessage != null || _warehouseCode == null || _approved) return false;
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

    if (command.intent == VoiceIntent.approve) {
      if (_lines.isEmpty) return 'Add items before reviewing.';
      if (!await confirmVoiceAction(context, 'Review stock count?',
          'Open the existing variance review. Confirm there before approval and stock update.') || !ready()) {
        return 'Approval cancelled.';
      }
      await _reviewVariance(session, voiceGuard: valid);
      return 'Variance review completed. Check the document status.';
    }

    return handleVoiceLines<StockCountLine>(
      context: context, ref: ref, command: command, valid: ready, companyId: session.companyId,
      lines: () => _lines, title: (line) => line.productTitle,
      code: (line) => line.productCode, barcode: (line) => line.barcode,
      identity: (line) => '${line.productTypeCode}/${line.productCode}',
      quantity: (line) => line.countQty, changeQty: _changeQty, remove: _removeLine,
      add: (product, quantity) => _addOrMergeProduct(product, quantity: quantity),
      rememberUndo: (undo) => _undoVoice = undo,
    );
  }

  @override
  String get scanTitle => 'Scan to count';

  @override
  Iterable<String> get addedBarcodes => _lines.map((line) => line.barcode);

  @override
  void showEntryProblem(String message) => setState(() => _errorMessage = message);

  @override
  ScannedItem addProduct(Product product) => _scanned(_addOrMergeProduct(product));

  ScannedItem _scanned(StockCountLine line) => ScannedItem(
    id: '${line.productTypeCode}_${line.productCode}',
    title: line.productTitle.isEmpty ? line.productCode : line.productTitle,
    detail: line.productCode,
    qty: line.countQty,
    setQty: (qty) {
      _changeQty(line, qty);
      return _scanned(line.copyWith(countQty: qty));
    },
  );

  /// Counts one more of [product], from a scan or the product search. The line
  /// moves to the top of the list, also when the product was already there.
  StockCountLine _addOrMergeProduct(Product product, {double quantity = 1}) {
    final existingIndex = _lines.indexWhere(
      (line) => line.isProduct(product.productTypeCode, product.productCode),
    );
    final existing = existingIndex == -1 ? null : _lines[existingIndex];
    final line = existing?.copyWith(countQty: existing.countQty + quantity) ??
        StockCountLine(
          productCode: product.productCode,
          productTypeCode: product.productTypeCode,
          productTitle: product.productTitle,
          priceWithGst: product.priceWithGst,
          cost: product.cost,
          countQty: quantity,
          barcode: product.productBarcode,
        );
    setState(() {
      _errorMessage = null;
      if (existing != null) _lines.removeAt(existingIndex);
      _lines.add(line);
      _latest = line;
      // Otherwise the new item could be hidden.
      entryController.clear();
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

  Future<void> _reviewVariance(AuthSession session, {VoiceGuard? voiceGuard}) async {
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
    if (!ok || (voiceGuard != null && !voiceGuard())) return;

    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VarianceReviewPage(
          lines: List.of(_lines),
          document: '${_savedId ?? 'New'} · ${_warehouseCode!}',
          warehouse: _warehouseCode!,
        ),
      ),
    );
    if (confirmed != true || !mounted || (voiceGuard != null && !voiceGuard())) return;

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
      _finish('Count $_savedId: stock updated');
    } catch (error) {
      if (mounted) setState(() => _errorMessage = 'Approved, but stock was not updated: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Leaves for the list, where a new count is on top, and says what was done.
  void _finish(String title) {
    ref.invalidate(stockCountSearchProvider);
    ref.invalidate(stockCountDetailProvider);
    if (!mounted) return;
    ref.read(stockCountTabProvider.notifier).state = 0;
    final warehouse = ref.read(currentWarehouseProvider.notifier);
    if (warehouse.state != null) warehouse.state = _warehouseCode;
    final qty = _lines.fold<double>(0, (sum, line) => sum + line.countQty);
    showAppToast(
      context,
      title: title,
      message: '${_lines.length} ${_lines.length == 1 ? 'item' : 'items'} · Counted ${formatQty(qty)}',
    );
    context.go('/stock-counts');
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
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      if (await _persist(session)) _finish('Count $_savedId saved');
    } catch (error) {
      if (mounted) setState(() => _errorMessage = 'Failed to save: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
