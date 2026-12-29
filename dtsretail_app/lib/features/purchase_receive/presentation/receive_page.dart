import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/services/barcode_scanner_service.dart';
import '../../../core/voice/voice_command.dart';
import '../../../core/voice/voice_context.dart';
import '../../../core/voice/voice_match.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../../shared/warehouse/current_warehouse.dart';
import '../../../shared/widgets/added_items.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/app_page_scaffold.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/grouped_list.dart';
import '../../../shared/widgets/totals_panel.dart';
import '../../authentication/domain/entities/auth_session.dart';
import '../../authentication/presentation/providers/auth_providers.dart';
import '../../pos_shift/presentation/shift_format.dart';
import '../../product/domain/entities/product.dart';
import '../../product/domain/product_search_key.dart';
import '../../product/presentation/providers/product_providers.dart';
import '../../product/presentation/widgets/product_thumb.dart';
import '../data/receive_repository.dart';
import '../domain/receive_models.dart';
import 'document_photo.dart';
import 'invoice_form.dart';
import 'line_price_sheet.dart';
import 'open_orders_page.dart';
import 'order_choice_sheet.dart';
import 'order_line_tile.dart';
import '../domain/scanned_invoice.dart';
import 'new_product_page.dart';
import 'scan_import_page.dart';
import 'scan_item_sheet.dart';
import 'scan_product_picker_page.dart';

/// Receives one supplier invoice: its amounts first, then its items until
/// they add up to the subtotal.
class ReceivePage extends ConsumerStatefulWidget {
  const ReceivePage({super.key, required this.suppCode, this.scan});

  final String suppCode;

  /// A supplier invoice scanned before the supplier was chosen. Its amounts
  /// start the invoice step, and its lines open once that step is done.
  final ScannedInvoice? scan;

  @override
  ConsumerState<ReceivePage> createState() => _ReceivePageState();
}

class _ReceivePageState extends ConsumerState<ReceivePage> {
  SupplierInvoice? _invoice;
  bool _editingInvoice = true;

  /// The last invoice read from a photo, and how far its lines got.
  late ScannedInvoice? _scanned = widget.scan;
  ScanImportProgress _progress = ScanImportProgress();
  String? _vendorWarning;

  /// Newest first.
  final List<ReceiveLine> _lines = [];
  String? _latestKey;
  final _filter = TextEditingController();
  final _scroll = ScrollController();
  String? _message;
  bool _busy = false;
  VoidCallback? _voiceUndo;

  /// Set once the receipt exists, so a retry resumes it instead of receiving twice.
  String? _receiveId;
  bool _approved = false;

  static const _toastBottom = 80.0;

  @override
  void dispose() {
    _filter.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String? get _companyId => switch (ref.read(authStateProvider)) {
    AuthAuthenticated(:final session) => session.companyId,
    _ => null,
  };

  String get _supplierName {
    final auth = ref.read(authStateProvider);
    if (auth is! AuthAuthenticated) return widget.suppCode;
    final supplier = (
      companyId: auth.session.companyId,
      branchId: auth.session.branchId,
      suppCode: widget.suppCode,
    );
    return ref.read(supplierTermsProvider(supplier)).valueOrNull?.name ?? widget.suppCode;
  }

  void _say(String message) => setState(() => _message = message);

  /// Runs [work] with the page blocked, and shows what went wrong.
  Future<T?> _load<T>(String failure, Future<T> Function() work) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      return await work();
    } catch (error) {
      if (mounted) _message = '$failure: $error';
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // Adding items

  Future<void> _scan(SupplierKey supplier) async {
    final code = (await ref.read(barcodeScannerServiceProvider).scan(context))?.trim();
    if (code == null || code.isEmpty || !mounted) return;
    await _addCode(supplier, code);
  }

  /// Enter in the box: adds a barcode, or else looks for the words on the open
  /// orders when no added item has them.
  void _submitEntry(SupplierKey supplier, {required bool hasMatches}) {
    final text = _filter.text.trim();
    if (text.isEmpty) return;
    if (isBarcode(text, [for (final l in _lines) l.barcode])) {
      // Empty at once, so the next hardware scan starts clean.
      setState(_filter.clear);
      _addCode(supplier, text);
    } else if (!hasMatches) {
      _openOrders(supplier, search: text);
    }
  }

  Future<void> _addCode(SupplierKey supplier, String code) async {

    // Scanned before with room left: one more of the same.
    final again = _lines.where((l) => l.matches(code) && l.canTakeMore).firstOrNull;
    if (again != null) {
      _put(again.copyWith(qty: again.qty + 1));
      return;
    }

    final lines = await _load('Could not look up $code', () async {
      final found = await ref
          .read(receiveRepositoryProvider)
          .findLines(supplier.companyId, supplier.branchId, supplier.suppCode, code);
      // The server also returns codes that only contain the scanned one.
      return found.where((l) => l.matches(code)).toList();
    });
    if (lines == null || !mounted) return;
    if (lines.isEmpty) return _addWithoutOrder(supplier, code);

    final currency = _invoice!.currCode;
    final added = {for (final l in _lines) l.key};
    String? blocked(PoLine l) => orderLineBlock(l, currCode: currency, isAdded: added.contains(l.key));
    final free = [for (final l in lines) if (blocked(l) == null) l];
    if (free.isEmpty) {
      return _say(
        lines.every((l) => added.contains(l.key))
            ? 'Everything due for $code is already added.'
            : '$code cannot be added. ${blocked(lines.firstWhere((l) => !added.contains(l.key)))}.',
      );
    }
    final picked = lines.length == 1
        ? lines.single
        : await showModalBottomSheet<PoLine>(
            context: context,
            isScrollControlled: true,
            builder: (_) => OrderChoiceSheet(lines: lines, currCode: currency, addedKeys: added),
          );
    if (picked != null && mounted) _put(ReceiveLine.fromOrder(picked, 1));
  }

  Future<void> _openOrders(SupplierKey supplier, {String search = ''}) async {
    final result = await Navigator.of(context).push<OpenOrdersResult>(
      MaterialPageRoute(
        builder: (_) => OpenOrdersPage(
          supplier: supplier,
          currCode: _invoice!.currCode,
          addedKeys: {for (final l in _lines) l.key},
          subtitle: '$_supplierName · into ${_invoice!.warehouse}',
          initialSearch: search,
        ),
      ),
    );
    if (result == null || !mounted) return;
    if (result.missingCode case final code?) return _addWithoutOrder(supplier, code);
    setState(() {
      _message = null;
      _latestKey = null;
      _filter.clear();
      _lines.insertAll(0, [for (final line in result.lines) ReceiveLine.fromOrder(line, line.outstandingQty)]);
    });
  }

  /// Delivered but on no open order: allowed for the supplier's own products,
  /// as on the web. The server raises the order when stock is updated.
  Future<void> _addWithoutOrder(SupplierKey supplier, String code) async {
    final found = await _load('Could not look up $code', () async {
      final product = await _findProduct(supplier.companyId, code);
      if (product == null) return (product: null, price: null);
      final price = await ref
          .read(receiveRepositoryProvider)
          .supplierPrice(supplier.companyId, supplier.suppCode, product.productTypeCode, product.productCode);
      return (product: product, price: price);
    });
    if (found == null || !mounted) return;
    final (:product, :price) = found;
    if (product == null) return _say('No product has the code $code.');
    if (price == null) {
      return _say('${product.productTitle} is not on an open order, and is not linked to this supplier.');
    }
    final currency = _invoice!.currCode;
    final samePrice = price.currCode.isEmpty || price.currCode == currency;
    final line = ReceiveLine(
      prodTypeCode: product.productTypeCode,
      prodCode: product.productCode,
      description: product.productTitle,
      barcode: product.productBarcode,
      qty: 1,
      unitPrice: samePrice ? price.price : 0,
      discInd: price.discInd,
      discVal: samePrice ? price.discVal : 0,
    );
    if (_lines.any((l) => l.key == line.key)) return _say('${line.description} is already added.');
    final add = await showAppDialog<bool>(
      context,
      icon: Icons.playlist_add_rounded,
      tone: AppTone.warning,
      title: 'Not on an open order',
      message: '${line.description} is not on an open order from this supplier. '
          'If you add it, an order is created for it when the stock is updated.',
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
          child: const Text('Add without an order'),
        ),
        TintedButton(label: 'Do not add', onPressed: () => Navigator.of(context, rootNavigator: true).pop(false)),
      ],
    );
    if (add != true || !mounted) return;
    _put(line);
    if (line.unitPrice == 0) await _editPrice(line);
  }

  Future<Product?> _findProduct(String companyId, String code) async {
    final byBarcode = await ref.read(findProductByBarcodeUsecaseProvider)(companyId: companyId, barcode: code);
    if (byBarcode != null) return byBarcode;
    final result = await ref
        .read(productRepositoryProvider)
        .search(companyId: companyId, searchString: code, searchKey: ProductSearchKey.code, page: 0, size: 50);
    return result.items.where((p) => p.productCode.toUpperCase() == code.toUpperCase()).firstOrNull;
  }

  Future<void> _scanDocument(SupplierKey supplier) async {
    final DocumentPhoto? photo;
    try {
      photo = await ref.read(documentPhotoProvider)(context);
    } catch (error) {
      // Camera or gallery access refused.
      if (mounted) _say('Could not get a photo: $error');
      return;
    }
    if (photo == null || !mounted) return;
    if (photo.bytes.length > 10 * 1024 * 1024) {
      return _say('That photo is too large. Take it again closer to the page.');
    }
    final scanned = await _load(
      'Could not read the document',
      () => ref.read(receiveRepositoryProvider).scanInvoice(supplier.companyId, photo!.bytes, photo.name),
    );
    if (scanned == null || !mounted) return;
    if (scanned.lines.isEmpty) {
      return _say('No item lines were found. Retake the photo flat and in good light.');
    }
    final matched = scanned.supplier?.suppCode;
    setState(() {
      _scanned = scanned;
      _progress = ScanImportProgress();
      _vendorWarning = matched != null && matched != widget.suppCode
          ? 'This invoice looks like it is from ${scanned.supplier!.name}, not $_supplierName. Check before adding.'
          : null;
    });
    await _openScan(supplier);
  }

  Future<void> _openScan(SupplierKey supplier) async {
    final scanned = _scanned;
    if (scanned == null || _invoice == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ScanImportPage(
          invoice: scanned,
          currCode: _invoice!.currCode,
          supplierName: _supplierName,
          vendorWarning: _vendorWarning,
          progress: _progress,
          onAdd: (item, product, checked) => _addScanned(supplier, item, product, checked),
          onPick: (context, item, price) => _pickScanned(context, supplier, item, price),
        ),
      ),
    );
  }

  /// Adds a checked scanned line at the invoice price: to its open order line
  /// (the user picks when there are several), or else without an order when
  /// the product is linked to this supplier.
  Future<String?> _addScanned(SupplierKey supplier, ScannedItem item, ScanProduct product, CheckedItem checked) async {
    final invoice = _invoice!;
    final repo = ref.read(receiveRepositoryProvider);
    try {
      final found = await repo.findLines(supplier.companyId, supplier.branchId, supplier.suppCode, product.productCode);
      if (!mounted) return null;
      final lines = [
        for (final l in found)
          if (l.prodTypeCode == product.productTypeCode && l.prodCode == product.productCode) l,
      ];
      final added = {for (final l in _lines) l.key};
      final free = [
        for (final l in lines)
          if (orderLineBlock(l, currCode: invoice.currCode, isAdded: added.contains(l.key)) == null) l,
      ];
      PoLine? order;
      if (free.length == 1) {
        order = free.single;
      } else if (free.length > 1) {
        order = await showModalBottomSheet<PoLine>(
          context: context,
          isScrollControlled: true,
          builder: (_) => OrderChoiceSheet(lines: lines, currCode: invoice.currCode, addedKeys: added),
        );
        if (order == null) return 'Choose the order line to add it to.';
      } else if (lines.isNotEmpty && lines.every((l) => added.contains(l.key))) {
        return 'Already added to this receipt.';
      } else if (lines.isNotEmpty) {
        return orderLineBlock(lines.firstWhere((l) => !added.contains(l.key)), currCode: invoice.currCode, isAdded: false);
      } else {
        final price = await repo.supplierPrice(supplier.companyId, supplier.suppCode, product.productTypeCode, product.productCode);
        if (price == null) return 'Not on an open order, and not linked to this supplier.';
      }
      if (!mounted) return null;
      final line = ReceiveLine(
        order: order,
        prodTypeCode: product.productTypeCode,
        prodCode: product.productCode,
        description: order?.description ?? product.title,
        barcode: order?.barcode ?? product.barcode,
        qty: checked.qty,
        unitPrice: checked.unitPrice,
        discInd: '%',
        discVal: checked.discountPercent,
      );
      if (order == null && _lines.any((l) => l.key == line.key)) return 'Already added to this receipt.';
      _put(line);
      return null;
    } catch (error) {
      return 'Not added: $error';
    }
  }

  Future<ScanProduct?> _pickScanned(BuildContext context, SupplierKey supplier, ScannedItem item, InvoicePrice price) {
    return Navigator.of(context).push<ScanProduct>(
      MaterialPageRoute(
        builder: (_) => ScanProductPickerPage(
          companyId: supplier.companyId,
          item: item,
          onNewProduct: (context) => _newProduct(context, supplier, item, price),
        ),
      ),
    );
  }

  Future<ScanProduct?> _newProduct(BuildContext context, SupplierKey supplier, ScannedItem item, InvoicePrice price) {
    final auth = ref.read(authStateProvider);
    if (auth is! AuthAuthenticated) return Future.value();
    final invoice = _invoice!;
    final terms = ref.read(supplierTermsProvider(supplier)).valueOrNull;
    return Navigator.of(context).push<ScanProduct>(
      MaterialPageRoute(
        builder: (_) => NewProductPage(
          item: item,
          price: price,
          context: (
            companyId: supplier.companyId,
            userId: auth.session.loginId,
            suppCode: supplier.suppCode,
            currCode: invoice.currCode,
            localCurrency: terms?.localCurrency ?? invoice.currCode,
            exchRate: invoice.exchRate,
          ),
        ),
      ),
    );
  }

  /// Puts [line] on top, in place of the same line if it is already there.
  void _put(ReceiveLine line) {
    setState(() {
      _message = null;
      _lines
        ..removeWhere((l) => l.key == line.key)
        ..insert(0, line);
      _latestKey = line.key;
      _filter.clear();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    showAppToast(
      context,
      title: line.qty == 1 ? 'Item added' : 'Item added · qty ${formatQuantity(line.qty)}',
      message: line.description,
      bottom: _toastBottom,
    );
  }

  void _replace(ReceiveLine line) {
    final index = _lines.indexWhere((l) => l.key == line.key);
    if (index != -1) setState(() => _lines[index] = line);
  }

  void _remove(ReceiveLine line) {
    final index = _lines.indexWhere((l) => l.key == line.key);
    if (index == -1) return;
    setState(() => _lines.removeAt(index));
    void restore() {
      if (_voiceUndo == restore) _voiceUndo = null;
      // Added again in the meantime: the new line stands.
      if (!mounted || _lines.any((l) => l.key == line.key)) return;
      setState(() => _lines.insert(index.clamp(0, _lines.length), line));
    }

    _voiceUndo = restore;
    showAppToast(
      context,
      icon: Icons.delete_outline_rounded,
      title: 'Item removed',
      message: line.description,
      bottom: _toastBottom,
      onUndo: restore,
    );
  }

  Future<void> _editPrice(ReceiveLine line) async {
    final changed = await showModalBottomSheet<ReceiveLine>(
      context: context,
      isScrollControlled: true,
      builder: (_) => LinePriceSheet(line: line, currCode: _invoice!.currCode),
    );
    if (changed != null && mounted) _replace(changed);
  }

  // Finishing

  Future<void> _complete(AuthSession session, SupplierTerms terms) async {
    final invoice = _invoice!;
    final money = '${invoice.currCode} ';
    final confirmed = await showAppDialog<bool>(
      context,
      icon: Icons.inventory_rounded,
      title: 'Complete this receipt?',
      message: 'The stock is added to ${invoice.warehouse}. This cannot be undone from the app.',
      summary: [
        ('Invoice', invoice.number),
        ('Subtotal', '$money${formatAmount(invoice.subTotal)}'),
        ('GST', '$money${formatAmount(invoice.gst)}'),
        ('Charges', '$money${formatAmount(invoice.chargesTotal)}'),
        ('Total', '$money${formatAmount(invoice.total)}'),
      ],
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
          child: const Text('Complete and add stock'),
        ),
        TintedButton(label: 'Not yet', onPressed: () => Navigator.of(context, rootNavigator: true).pop(false)),
      ],
    );
    if (confirmed == true && mounted) await _submit(session, terms);
  }

  Future<void> _submit(AuthSession session, SupplierTerms terms) async {
    final repo = ref.read(receiveRepositoryProvider);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      _receiveId ??= await repo.create(
        buildReceivePayload(
          companyId: session.companyId,
          branchId: session.branchId,
          suppCode: widget.suppCode,
          gstCode: terms.gstCode,
          shipMode: terms.shipMode,
          creditTerm: terms.creditTerm,
          today: DateTime.now(),
          invoice: _invoice!,
          // In the order they were added.
          lines: _lines.reversed.toList(),
        ),
        session.loginId,
      );
      if (!_approved) {
        await repo.approve(session.companyId, session.branchId, _receiveId!, session.loginId);
        _approved = true;
      }
      await repo.updateStock(session.companyId, session.branchId, _receiveId!, session.loginId);
      if (!mounted) return;
      ref.invalidate(openOrdersProvider);
      ref.invalidate(suppliersToReceiveProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Stock received on $_receiveId')));
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = _receiveId == null
            ? 'Not saved: $error'
            : '$_receiveId is saved but ${_approved ? 'stock was not updated' : 'not approved'}: $error';
      });
    }
  }

  // Leaving

  Future<void> _onBack() async {
    if (_busy) return;
    if (!_editingInvoice && _receiveId == null) return setState(() => _editingInvoice = true);
    final leave = await showAppDialog<bool>(
      context,
      icon: Icons.warning_amber_rounded,
      tone: AppTone.warning,
      title: _receiveId == null ? 'Leave without receiving?' : 'Leave $_receiveId unfinished?',
      message: _receiveId == null
          ? 'The invoice and its items are not saved.'
          : 'It is saved, but the stock is not updated yet. You can finish it on the web.',
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(false),
          child: const Text('Stay here'),
        ),
        TintedButton(
          label: 'Leave',
          tone: AppTone.danger,
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
        ),
      ],
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    final session = auth.session;
    final supplier = (companyId: session.companyId, branchId: session.branchId, suppCode: widget.suppCode);
    final terms = ref.watch(supplierTermsProvider(supplier));
    final loaded = terms.asData?.value;
    final invoice = _editingInvoice ? null : _invoice;

    return VoiceContextScope(handler: _handleVoice, child: PopScope(
      canPop: _invoice == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: AppPageScaffold(
        currentPath: '/receive',
        title: invoice == null ? 'Supplier invoice' : 'Receive items',
        subtitle: [
          loaded?.name ?? widget.suppCode,
          if (invoice != null) ...[invoice.number, invoice.warehouse],
        ].join(' · '),
        showBack: true,
        showBottomNav: false,
        bottomBar: invoice == null || loaded == null ? null : _bottomBar(session, loaded, invoice),
        body: terms.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => AppErrorView(
            message: '$error',
            onRetry: () => ref.invalidate(supplierTermsProvider(supplier)),
          ),
          data: (terms) => invoice == null
              ? InvoiceForm(
                  supplier: supplier,
                  terms: terms,
                  initialWarehouse: ref.read(currentWarehouseProvider),
                  initial: _invoice,
                  hasItems: _lines.isNotEmpty,
                  scanned: switch (widget.scan) {
                    final scan? => (number: scan.invoiceNo, date: scan.invoiceDate, subTotal: scan.subtotal, gst: scan.tax),
                    null => null,
                  },
                  onDone: (invoice) {
                    final first = _invoice == null;
                    setState(() {
                      _invoice = invoice;
                      _editingInvoice = false;
                    });
                    // Straight on to the lines of an invoice scanned first.
                    if (first && widget.scan != null) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) _openScan(supplier);
                      });
                    }
                  },
                )
              : IgnorePointer(ignoring: _busy || _receiveId != null, child: _items(supplier, invoice)),
        ),
      ),
    ));
  }

  Future<String> _handleVoice(VoiceCommand command, VoiceGuard valid) async {
    final auth = ref.read(authStateProvider);
    if (auth is! AuthAuthenticated || _invoice == null || _editingInvoice) {
      return 'Complete the supplier invoice details first.';
    }
    final session = auth.session;
    final supplier = (companyId: session.companyId, branchId: session.branchId, suppCode: widget.suppCode);
    final terms = ref.read(supplierTermsProvider(supplier)).asData?.value;
    bool ready() {
      if (!mounted || !valid() || _busy || _editingInvoice || _invoice == null || _receiveId != null) return false;
      final current = ref.read(authStateProvider);
      return current is AuthAuthenticated &&
          current.session.companyId == session.companyId &&
          current.session.branchId == session.branchId &&
          current.session.loginId == session.loginId;
    }
    if (!ready() || terms == null) return 'This receipt is not editable.';
    if (command.intent == VoiceIntent.undo) {
      final undo = _voiceUndo;
      _voiceUndo = null;
      if (undo == null) return 'Nothing to undo.';
      undo();
      return 'Undo requested. Review the item grid.';
    }
    if (const {VoiceIntent.save, VoiceIntent.approve, VoiceIntent.complete}.contains(command.intent)) {
      if (_lines.isEmpty || matchDifference(_invoice!, _lines) != 0 || _lines.any((l) => l.isOver)) {
        return 'The receipt must match the invoice and outstanding quantities before completion.';
      }
      // This module has one completion flow: save, approve and post. Do not
      // translate "save" or "approve" into that broader action.
      if (command.intent != VoiceIntent.complete) return 'Say complete receipt to review and confirm receiving stock.';
      if (!await confirmVoiceAction(context, 'Complete this receipt?',
          'This will save, approve and post stock after the existing receipt confirmation.') || !ready()) {
        return 'Receipt completion cancelled.';
      }
      await _complete(session, terms);
      return 'Completion request finished. Check the receipt status.';
    }
    final matches = rankVoiceMatches(_lines, command.target, title: (l) => l.description,
        code: (l) => l.prodCode, barcode: (l) => l.barcode);
    if (command.intent == VoiceIntent.add && matches.isEmpty) {
      // Order and currency enforcement belongs to the existing picker. Do
      // not fabricate a receipt line or choose an order for the user.
      _voiceUndo = null;
      await _openOrders(supplier, search: command.target);
      return 'Order selection finished. Review the item grid and receiving quantity.';
    }
    if (const {VoiceIntent.setPrice, VoiceIntent.setDiscount, VoiceIntent.clearDiscount}.contains(command.intent)) {
      final line = await chooseVoiceMatch(context, matches, command.target,
          title: (l) => l.description, code: (l) => l.prodCode, barcode: (l) => l.barcode,
          subtitle: (l) => l.order?.docNo ?? 'No order');
      if (line == null || !ready()) return 'No item selected.';
      final changed = switch (command.intent) {
        VoiceIntent.setPrice => line.copyWith(unitPrice: command.value),
        VoiceIntent.clearDiscount => line.copyWith(discVal: 0),
        _ => line.copyWith(discInd: command.percent ? '%' : r'$', discVal: command.value),
      };
      if (!changed.unitNett.isFinite || changed.unitNett < 0) return 'Discount cannot exceed price.';
      if (!await confirmVoiceAction(context, 'Change invoice price?',
          '${line.description}: ${_invoice!.currCode} ${changed.unitNett} net each') || !ready()) {
        return 'Price change cancelled.';
      }
      if (!_lines.any((l) => identical(l, line))) return 'Item changed. Please try again.';
      _replace(changed);
      _voiceUndo = () {
        if (_lines.any((l) => identical(l, changed))) _replace(line);
      };
      return 'Invoice price fields populated.';
    }
    final effective = command.intent == VoiceIntent.add
        ? VoiceCommand(VoiceIntent.increaseQty, target: command.target, value: command.value)
        : command;
    return handleVoiceLines<ReceiveLine>(
      context: context, ref: ref, command: effective, valid: ready, companyId: session.companyId,
      lines: () => _lines, title: (l) => l.description, code: (l) => l.prodCode,
      barcode: (l) => l.barcode, identity: (l) => l.key, quantity: (l) => l.qty,
      changeQty: (l, qty) => _replace(l.copyWith(qty: qty)), remove: _remove,
      validateQty: (l, qty) => l.order != null && qty > l.order!.outstandingQty
          ? 'Quantity exceeds outstanding order quantity.' : null,
      rememberUndo: (undo) => _voiceUndo = undo,
    );
  }

  Widget _bottomBar(AuthSession session, SupplierTerms terms, SupplierInvoice invoice) {
    if (_busy) return const Center(heightFactor: 1.5, child: CircularProgressIndicator());
    if (_receiveId != null) {
      return FilledButton(onPressed: () => _submit(session, terms), child: const Text('Retry'));
    }
    final ready = matchDifference(invoice, _lines) == 0 && !_lines.any((l) => l.isOver);
    return BottomActions(
      children: [
        FilledButton(
          onPressed: ready ? () => _complete(session, terms) : null,
          child: const Text('Complete receipt'),
        ),
      ],
    );
  }

  Widget _items(SupplierKey supplier, SupplierInvoice invoice) {
    final shown = [
      for (final l in _lines)
        if (matchesItemSearch(_filter.text, [l.description, l.prodCode, l.barcode, l.order?.docNo ?? ''])) l,
    ];
    final difference = matchDifference(invoice, _lines);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                button: true,
                label: 'Change invoice',
                child: GestureDetector(
                  onTap: () => setState(() => _editingInvoice = true),
                  child: TotalsPanel(
                    matched: _lines.isNotEmpty && difference == 0 && !_lines.any((l) => l.isOver),
                    totals: [
                      (key: const Key('total_items'), label: 'Items', value: '${_lines.length}', icon: Icons.format_list_bulleted_rounded),
                      (key: const Key('total_goods'), label: 'Items total', value: '${invoice.currCode} ${formatAmount(itemsTotal(_lines))}', icon: Icons.inventory_2_outlined),
                      (key: const Key('total_invoice'), label: 'Invoice subtotal', value: '${invoice.currCode} ${formatAmount(invoice.subTotal)}', icon: Icons.receipt_long_outlined),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _MatchStatus(difference: difference, currCode: invoice.currCode, isOver: _lines.any((l) => l.isOver)),
              if (_message != null) ...[
                const SizedBox(height: 8),
                BannerCard(tone: AppTone.warning, icon: Icons.info_outline_rounded, title: _message!),
              ],
            ],
          ),
        ),
        Expanded(
          child: GroupedListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            header: _header(supplier, shown.length),
            heading: const AddedItemsHeading(
              qtyLabel: 'Receive',
              columns: [_orderColumn, _dueColumn],
              columnsAfterQty: [_priceColumn, _amountColumn],
            ),
            itemCount: shown.length,
            itemBuilder: (_, index, place) => _itemRow(shown[index], invoice.currCode, place),
            footer: _lines.isEmpty ? null : const AddedItemsHint(),
          ),
        ),
      ],
    );
  }

  static const ItemColumn _orderColumn = (label: 'Order', width: 130, end: false);
  static const ItemColumn _dueColumn = (label: 'Due', width: 60, end: true);
  static const ItemColumn _priceColumn = (label: 'Each', width: 84, end: true);
  static const ItemColumn _amountColumn = (label: 'Amount', width: 100, end: true);

  Widget _header(SupplierKey supplier, int shownCount) => AddedItemsHeader(
    controller: _filter,
    hint: 'Find or add an item',
    findLabel: 'Search the open orders',
    emptyMessage: 'No items yet. Scan an item, or choose from the purchase orders.',
    shownCount: shownCount,
    totalCount: _lines.length,
    onChanged: () => setState(() {}),
    onSubmitted: (_) => _submitEntry(supplier, hasMatches: shownCount > 0),
    onScan: () => _scan(supplier),
    onFindProducts: () => _openOrders(supplier, search: _filter.text.trim()),
    actions: Row(
      children: [
        Expanded(
          child: TintedButton(
            label: 'Purchase orders',
            icon: Icons.receipt_long_outlined,
            height: 44,
            onPressed: () => _openOrders(supplier),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _scanned == null
              ? TintedButton(
                  label: 'Read from photo',
                  icon: Icons.document_scanner_outlined,
                  height: 44,
                  onPressed: () => _scanDocument(supplier),
                )
              : TintedButton(
                  key: const Key('open_scan'),
                  label: 'Invoice lines',
                  icon: Icons.fact_check_outlined,
                  height: 44,
                  onPressed: () => _openScan(supplier),
                ),
        ),
      ],
    ),
  );

  Widget _itemRow(ReceiveLine line, String currCode, RowPlace place) {
    final t = context.tokens;
    final order = line.order;
    const strong = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
    final over = line.isOver
        ? Text(
            'Only ${formatQuantity(order!.outstandingQty)} due on this order',
            style: TextStyle(color: t.dangerFg, fontSize: 12, fontWeight: FontWeight.w600),
          )
        : null;
    return AddedItemRow(
      key: ValueKey(line.key),
      id: line.key,
      title: line.description,
      subtitle: order == null
          ? 'No order · ${line.prodCode}'
          : '${order.docNo} · ${formatQuantity(order.outstandingQty)} due',
      qty: line.qty,
      place: place,
      isLatest: line.key == _latestKey,
      onQtyChanged: (qty) => _replace(line.copyWith(qty: qty < 0 ? 0 : qty)),
      onRemove: () => _remove(line),
      options: [(icon: Icons.edit_outlined, label: 'Change price', onTap: () => _editPrice(line))],
      columns: [
        (
          _orderColumn,
          Text(order?.docNo ?? 'No order', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.muted, fontSize: 13)),
        ),
        (
          _dueColumn,
          Text(
            order == null ? '–' : formatQuantity(order.outstandingQty),
            style: strong.copyWith(color: line.isOver ? t.dangerFg : null),
          ),
        ),
      ],
      columnsAfterQty: [
        (_priceColumn, Text(formatAmount(line.unitNett), style: strong)),
        (_amountColumn, Text(formatAmount(line.amount), style: strong)),
      ],
      leading: _companyId == null
          ? null
          : ProductThumb(
              companyId: _companyId!,
              productTypeCode: line.prodTypeCode,
              productCode: line.prodCode,
              heroPrefix: 'receive-line',
            ),
      detail: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => _editPrice(line),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Flexible(
                    child: IconValue(icon: Icons.sell_outlined, label: 'Price', text: '${formatAmount(line.unitNett)} each'),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.edit_outlined, size: 15, color: t.primary, semanticLabel: 'Change price'),
                  const Spacer(),
                  IconValue(
                    icon: Icons.payments_outlined,
                    label: 'Amount',
                    text: '$currCode ${formatAmount(line.amount)}',
                    strong: true,
                  ),
                ],
              ),
            ),
          ),
          ?over,
        ],
      ),
    );
  }
}

/// Says whether the items add up to the invoice, and by how much they are off.
class _MatchStatus extends StatelessWidget {
  const _MatchStatus({required this.difference, required this.currCode, required this.isOver});

  final double difference;
  final String currCode;

  /// An item has more than its order still has due.
  final bool isOver;

  @override
  Widget build(BuildContext context) {
    final amount = '$currCode ${formatAmount(difference.abs())}';
    final (tone, icon, text) = switch (difference) {
      0 when isOver => (AppTone.warning, Icons.error_outline_rounded, 'Amounts match, but an item is over its order'),
      0 => (AppTone.success, Icons.check_circle_rounded, 'Items match the invoice subtotal'),
      < 0 => (AppTone.info, Icons.pending_outlined, '$amount still to add'),
      _ => (AppTone.danger, Icons.error_outline_rounded, '$amount more than the invoice'),
    };
    final (bg, fg) = toneColors(context, tone);
    return AnimatedContainer(
      key: const Key('match_status'),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadii.control)),
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
            child: Icon(icon, key: ValueKey(icon), size: 18, color: fg),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(color: fg, fontSize: 13, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}
