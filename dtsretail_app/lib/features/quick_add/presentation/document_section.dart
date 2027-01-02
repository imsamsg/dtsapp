import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/warehouse/current_warehouse.dart';
import '../../../shared/warehouse/warehouse.dart';
import '../../../shared/warehouse/warehouse_providers.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/qty_stepper.dart';
import '../../authentication/domain/entities/auth_session.dart';
import '../../product/domain/entities/product.dart';
import '../../stock_count/domain/entities/stock_count.dart';
import '../../stock_count/presentation/providers/stock_count_providers.dart';
import '../../stock_pick/domain/entities/stock_pick.dart';
import '../../stock_pick/presentation/providers/stock_pick_providers.dart';
import '../data/quick_add_service.dart';
import '../domain/quick_add.dart';
import 'quick_add_providers.dart';
import 'quick_add_sheet.dart';
import 'quick_add_widgets.dart';
import 'shelf_dialogs.dart';

/// An open pick or count as the drop-down shows it.
typedef _Doc = ({String docNo, String warehouse, int items, String date});

_Doc _ofPick(StockPick p) => (docNo: p.stockPickId, warehouse: p.whseCode, items: p.totalItems, date: p.stockPickDate);

_Doc _ofCount(StockCount c) => (docNo: c.stockcntId, warehouse: c.whseCode, items: c.totalItems, date: c.stockcntDate);

/// The pick or count part of the Quick Add sheet.
class DocumentSection extends ConsumerStatefulWidget {
  const DocumentSection({
    super.key,
    required this.type,
    required this.session,
    required this.product,
    required this.onWarehouse,
  });

  final QuickAddType type;
  final AuthSession session;
  final Product product;
  final ValueChanged<String?> onWarehouse;

  @override
  ConsumerState<DocumentSection> createState() => _DocumentSectionState();
}

class _DocumentSectionState extends ConsumerState<DocumentSection> {
  late final _service = QuickAddService(ProviderScope.containerOf(context, listen: false), widget.session);
  late final _notifier = ref.read(
    quickAddProvider((companyId: widget.session.companyId, branchId: widget.session.branchId)).notifier,
  );

  /// Open documents, newest number first. Null while they load.
  List<_Doc>? _docs;

  /// Null to start a new document.
  String? _docNo;
  StockPick? _pick;
  StockCount? _count;
  String? _newWarehouse;

  /// The open document shown last, to go back to from New.
  String? _lastExisting;

  /// The user chose to start a new document.
  bool _wantNew = false;
  String? _shelf;

  /// Typed for this add and not yet in the count.
  final Set<String> _newShelves = {};
  double _qty = 1;
  late bool _keep;
  bool _listOpen = false;
  bool _busy = false;

  /// A confirmation is open over the sheet, which is not working meanwhile.
  bool _asking = false;
  String? _error;

  bool get _isPick => widget.type == QuickAddType.pick;
  String get _noun => _isPick ? 'pick' : 'count';

  QuickAddDoc? get _pin {
    final pin = ref
        .read(quickAddProvider((companyId: widget.session.companyId, branchId: widget.session.branchId)))
        .pin;
    return pin?.type == widget.type ? pin : null;
  }

  @override
  void initState() {
    super.initState();
    _keep = _pin != null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDocs());
  }

  Future<List<_Doc>> _search([String? text]) async {
    final session = widget.session;
    final docs = _isPick
        ? (await ref.read(searchStockPicksUsecaseProvider)(
            companyId: session.companyId,
            branchId: session.branchId,
            status: 'OPEN',
            search: text,
          )).items.map(_ofPick)
        : (await ref.read(searchStockCountsUsecaseProvider)(
            companyId: session.companyId,
            branchId: session.branchId,
            status: 'OPEN',
            search: text,
          )).items.map(_ofCount);
    return newestFirst(docs, (d) => d.docNo);
  }

  Future<void> _loadDocs() async {
    setState(() => _error = null);
    try {
      final docs = await _search();
      if (!mounted) return;
      final first = _pin?.docNo ?? docs.firstOrNull?.docNo;
      setState(() {
        _docs = docs;
        _wantNew = first == null;
      });
      await _select(first);
    } catch (error) {
      if (mounted) setState(() => _error = quickAddError(error));
    }
  }

  /// Shows [docNo] and reads its lines.
  Future<void> _select(String? docNo) async {
    setState(() {
      _docNo = docNo;
      if (docNo != null) _wantNew = false;
      _pick = null;
      _count = null;
      _shelf = null;
      _newShelves.clear();
      _listOpen = false;
      _error = null;
    });
    if (docNo == null) return;
    _lastExisting = docNo;
    try {
      if (_isPick) {
        final pick = await _service.openPick(docNo);
        if (mounted && _docNo == docNo) setState(() => _pick = pick);
      } else {
        final count = await _service.openCount(docNo);
        if (!mounted || _docNo != docNo) return;
        final pin = _pin;
        setState(() {
          _count = count;
          if (pin != null && pin.docNo == docNo) _shelf = pin.shelf;
        });
      }
    } catch (error) {
      if (!mounted || _docNo != docNo) return;
      setState(() => _error = quickAddError(error));
      if (error is DocumentNotOpen) {
        setState(() {
          _docs = [...?_docs?.where((d) => d.docNo != docNo)];
          _docNo = null;
        });
      }
    }
  }

  void _setKeep(bool keep) {
    setState(() => _keep = keep);
    // Switching it off forgets the kept document at once.
    if (!keep && _pin != null) _notifier.forgetPin();
  }

  Future<void> _newShelf() async {
    final shelf = await askShelfNumber(context);
    if (shelf == null || !mounted) return;
    setState(() {
      _newShelves.add(shelf);
      _shelf = shelf;
    });
  }

  Future<void> _add(String? warehouse) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final docNo = _docNo;
    final qty = _qty;
    try {
      QuickAddDoc? doc;
      if (_isPick) {
        doc = await _service.addToPick(docNo: docNo, warehouse: warehouse!, product: widget.product, qty: qty);
      } else {
        final shelf = _shelf!;
        Future<void> save() async => doc = await _service.addToCount(
          docNo: docNo,
          warehouse: warehouse!,
          product: widget.product,
          qty: qty,
          shelf: shelf,
        );
        var asked = false;
        if (docNo != null) {
          final count = await _service.openCount(docNo);
          if (!mounted) return;
          final stand = shelfStand(count.lines, widget.product, shelf);
          if (stand.onShelf > 0 || stand.unshelved > 0) {
            asked = true;
            setState(() => _asking = true);
            final added = await confirmShelfAdd(
              context,
              product: widget.product,
              docNo: docNo,
              warehouse: count.whseCode,
              shelf: shelf,
              stand: stand,
              qty: qty,
              save: save,
            );
            if (mounted) setState(() => _asking = false);
            if (!added) {
              if (mounted) setState(() => _busy = false);
              return;
            }
          }
        }
        if (!asked) await save();
      }
      final saved = doc!;
      await _notifier.added(saved, pin: _keep);
      if (!mounted) return;
      Navigator.of(context).pop(QuickAddDone('Added ${quickQty(qty)} to ${saved.docNo}', widget.product.productTitle));
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = quickAddError(error);
        });
      }
    }
  }

  Future<void> _searchOlder() async {
    final docNo = await showDialog<String>(
      context: context,
      builder: (_) => _OlderDialog(title: 'Search older ${_noun}s', search: _search),
    );
    if (docNo != null && mounted) await _select(docNo);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final all = ref.watch(warehousesProvider(widget.session.companyId));
    final offered = activeWarehouses(all.valueOrNull ?? const []);
    final newWarehouse =
        _newWarehouse ?? defaultWarehouse(offered, [ref.watch(currentWarehouseProvider)], widget.session.branchId);
    final docs = _docs;
    final listed = docs?.where((d) => d.docNo == _docNo).firstOrNull;
    final warehouse = _docNo == null ? newWarehouse : _pick?.whseCode ?? _count?.whseCode ?? listed?.warehouse;
    widget.onWarehouse(warehouse);
    if (docs == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: _error == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  BannerCard(tone: AppTone.danger, title: _error!),
                  TextButton(onPressed: _loadDocs, child: const Text('Retry')),
                ],
              ),
      );
    }

    final loaded = _docNo == null || _pick != null || _count != null;
    final needsShelf = !_isPick && _shelf == null;
    final label = !_wantNew && _docNo == null
        ? 'Choose a $_noun'
        : needsShelf
        ? 'Choose a shelf'
        : _docNo == null
        ? 'Create $_noun and add'
        : _isPick
        ? 'Add to $_docNo'
        : 'Add to shelf $_shelf';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const QuickAddLabel('Document'),
        SegmentedTabs(
          key: const Key('quick_add_mode'),
          labels: ['Existing $_noun', 'New $_noun'],
          icons: const [Icons.description_outlined, Icons.add_circle_outline_rounded],
          selected: _wantNew ? 1 : 0,
          onChanged: (i) {
            if (_busy) return;
            if (i == 1) {
              setState(() => _wantNew = true);
              _select(null);
            } else {
              setState(() => _wantNew = false);
              final back = _lastExisting ?? docs.firstOrNull?.docNo;
              if (back != null) {
                _select(back);
              } else {
                setState(() => _listOpen = true);
              }
            }
          },
        ),
        const SizedBox(height: 8),
        if (_wantNew)
          DropdownButtonFormField<String>(
            key: const Key('quick_add_new_warehouse'),
            initialValue: newWarehouse,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Warehouse for the new document',
              prefixIcon: Icon(Icons.warehouse_outlined),
            ),
            items: [
              for (final w in offered) DropdownMenuItem(value: w.code, child: Text('${w.code} · ${w.description}')),
            ],
            onChanged: _busy ? null : (code) => setState(() => _newWarehouse = code),
          )
        else ...[
          InkWell(
            key: const Key('quick_add_document'),
            borderRadius: BorderRadius.circular(AppRadii.control),
            onTap: _busy ? null : () => setState(() => _listOpen = !_listOpen),
            child: QuickAddField(
              icon: _isPick ? Icons.description_outlined : Icons.fact_check_outlined,
              title: _docNo ?? 'Choose an open $_noun',
              subtitle: _docNo == null
                  ? (docs.isEmpty ? 'No open ${_noun}s. Use New $_noun.' : '${docs.length} open')
                  : _describe(offered, warehouse, listed),
              open: _listOpen,
              trailing: _docNo == null ? null : const StatusPill(label: 'Open', tone: AppTone.success),
            ),
          ),
          if (_listOpen) _list(docs, offered, newWarehouse),
        ],
        if (!_isPick) ..._shelfChips(),
        const QuickAddLabel('Quantity'),
        Row(
          children: [
            QtyStepper(qty: _qty, min: 1, onChanged: (qty) => setState(() => _qty = qty)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(_standing(loaded), style: TextStyle(color: t.muted, fontSize: 12, height: 1.4)),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(AppRadii.control)),
          child: Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              key: const Key('quick_add_keep'),
              value: _keep,
              onChanged: _busy ? null : _setKeep,
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              secondary: Icon(Icons.push_pin_outlined, color: t.primary),
              title: Text(
                _docNo == null
                    ? 'Use this $_noun for next adds'
                    : 'Use $_docNo${!_isPick && _shelf != null ? ' · $_shelf' : ''} for next adds',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'Next Quick Add skips this sheet and asks to confirm',
                style: TextStyle(color: t.muted, fontSize: 11.5),
              ),
            ),
          ),
        ),
        if (_error case final error?) ...[
          const SizedBox(height: 10),
          BannerCard(tone: AppTone.danger, title: error),
          if (!loaded) TextButton(onPressed: () => _select(_docNo), child: const Text('Retry')),
        ],
        const SizedBox(height: 16),
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            key: const Key('quick_add_submit'),
            onPressed: _busy || !loaded || needsShelf || warehouse == null || (!_wantNew && _docNo == null)
                ? null
                : () => _add(warehouse),
            icon: _busy && !_asking
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.add_box_outlined, size: 20),
            label: Text(label),
          ),
        ),
      ],
    );
  }

  String _describe(List<Warehouse> offered, String? code, _Doc? listed) {
    final name = offered.where((w) => w.code == code).map((w) => w.description).firstOrNull;
    final items = _pick?.lines.length ?? _count?.lines.length ?? listed?.items;
    final date = shortDay(_pick?.stockPickDate ?? _count?.stockcntDate ?? listed?.date ?? '');
    return [
      ?code,
      ?name,
      if (_docNo == null) 'numbered when first saved',
      if (_docNo != null && items != null) '$items ${items == 1 ? 'item' : 'items'}',
      if (_docNo != null && date.isNotEmpty) date,
    ].join(' · ');
  }

  String _standing(bool loaded) {
    if (!loaded) return 'Reading the $_noun…';
    if (_isPick) {
      final have = _pick == null ? 0.0 : pickQtyOf(_pick!.lines, widget.product);
      return 'Already in this pick: ${quickQty(have)}\nAfter adding: ${quickQty(have + _qty)}';
    }
    final shelf = _shelf;
    if (shelf == null) return 'Every count add needs a shelf.';
    final lines = _count?.lines ?? const [];
    final stand = shelfStand(lines, widget.product, shelf);
    final elsewhere = [
      for (final line in lines)
        if (line.isProduct(widget.product.productTypeCode, widget.product.productCode))
          for (final s in line.shelves)
            if (!s.isShelf(shelf)) 'On ${s.shelfId}: ${quickQty(s.quantity)}',
    ];
    return [
      'On shelf $shelf: ${stand.onShelf == 0 ? 'not yet' : quickQty(stand.onShelf)}',
      ...elsewhere,
      if (stand.unshelved > 0) 'No shelf: ${quickQty(stand.unshelved)}',
    ].join('\n');
  }

  List<Widget> _shelfChips() {
    final t = context.tokens;
    final shelves = {...shelvesOf(_count?.lines ?? const []), ..._newShelves, ?_shelf?.toUpperCase()}.toList()..sort();
    return [
      const QuickAddLabel('Shelf'),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final shelf in shelves)
            ChoiceChip(
              label: Text(shelf),
              selected: shelf == _shelf?.toUpperCase(),
              onSelected: (_) => setState(() => _shelf = shelf),
            ),
          ActionChip(
            key: const Key('new_shelf'),
            avatar: Icon(Icons.add_rounded, size: 18, color: t.primary),
            label: const Text('New shelf'),
            onPressed: _newShelf,
          ),
        ],
      ),
    ];
  }

  Widget _list(List<_Doc> docs, List<Warehouse> offered, String? newWarehouse) {
    final t = context.tokens;
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Text(
        text,
        style: TextStyle(color: t.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .4),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading('OPEN ${_noun.toUpperCase()}S · NEWEST FIRST'),
            for (final doc in docs)
              ListTile(
                dense: true,
                selected: doc.docNo == _docNo,
                selectedTileColor: t.tint,
                leading: Icon(Icons.check_rounded, color: doc.docNo == _docNo ? t.primary : Colors.transparent),
                title: Text(doc.docNo, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  [doc.warehouse, '${doc.items} ${doc.items == 1 ? 'item' : 'items'}', shortDay(doc.date)].join(' · '),
                ),
                trailing: const StatusPill(label: 'Open', tone: AppTone.success),
                onTap: () {
                  setState(() => _wantNew = false);
                  _select(doc.docNo);
                },
              ),
            ListTile(
              dense: true,
              leading: const SizedBox(width: 24),
              title: Text(
                'Search older ${_noun}s…',
                style: TextStyle(color: t.primary, fontWeight: FontWeight.w600),
              ),
              onTap: _searchOlder,
            ),
          ],
        ),
      ),
    );
  }
}

/// Finds an open document by part of its number.
class _OlderDialog extends StatefulWidget {
  const _OlderDialog({required this.title, required this.search});

  final String title;
  final Future<List<_Doc>> Function(String text) search;

  @override
  State<_OlderDialog> createState() => _OlderDialogState();
}

class _OlderDialogState extends State<_OlderDialog> {
  final _controller = TextEditingController();
  List<_Doc>? _found;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final found = await widget.search(text);
      if (mounted) setState(() => _found = found);
    } catch (error) {
      if (mounted) setState(() => _error = quickAddError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SizedBox(
      width: 360,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('older_doc_no'),
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Document number',
                suffixIcon: IconButton(tooltip: 'Search', icon: const Icon(Icons.search_rounded), onPressed: _find),
              ),
              onSubmitted: (_) => _find(),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_error case final error?) Text(error),
            if (_found != null && _found!.isEmpty)
              const Padding(padding: EdgeInsets.all(12), child: Text('No open document matches.')),
            for (final doc in _found ?? const <_Doc>[])
              ListTile(
                dense: true,
                title: Text(doc.docNo),
                subtitle: Text('${doc.warehouse} · ${shortDay(doc.date)}'),
                onTap: () => Navigator.of(context).pop(doc.docNo),
              ),
          ],
        ),
      ),
    ),
    actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel'))],
  );
}
