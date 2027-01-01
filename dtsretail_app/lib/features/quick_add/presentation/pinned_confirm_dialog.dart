import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/warehouse/warehouse_providers.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/qty_stepper.dart';
import '../../authentication/domain/entities/auth_session.dart';
import '../../product/domain/entities/product.dart';
import '../../stock_count/domain/entities/stock_count.dart';
import '../../stock_pick/domain/entities/stock_pick.dart';
import '../data/quick_add_service.dart';
import '../domain/quick_add.dart';
import 'quick_add_widgets.dart';
import 'shelf_dialogs.dart';

/// What the confirmation for a pinned document ended with.
sealed class PinnedOutcome {}

class PinnedAdded extends PinnedOutcome {
  PinnedAdded(this.doc, this.qty);
  final QuickAddDoc doc;
  final double qty;
}

class PinnedChange extends PinnedOutcome {}

/// The document can no longer be added to.
class PinnedGone extends PinnedOutcome {}

/// The short "add to it?" shown on every Quick Add while a document is kept.
class PinnedConfirmDialog extends ConsumerStatefulWidget {
  const PinnedConfirmDialog({super.key, required this.session, required this.pin, required this.product});

  final AuthSession session;
  final QuickAddDoc pin;
  final Product product;

  @override
  ConsumerState<PinnedConfirmDialog> createState() => _PinnedConfirmDialogState();
}

class _PinnedConfirmDialogState extends ConsumerState<PinnedConfirmDialog> {
  late final _service = QuickAddService(ProviderScope.containerOf(context, listen: false), widget.session);
  StockPick? _pick;
  StockCount? _count;
  double _qty = 1;
  bool _busy = false;
  String? _error;

  QuickAddDoc get _pin => widget.pin;
  bool get _isPick => _pin.type == QuickAddType.pick;
  bool get _loaded => _pick != null || _count != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      if (_isPick) {
        final pick = await _service.openPick(_pin.docNo);
        if (mounted) setState(() => _pick = pick);
      } else {
        final count = await _service.openCount(_pin.docNo);
        if (mounted) setState(() => _count = count);
      }
    } on DocumentNotOpen {
      if (mounted) Navigator.of(context).pop(PinnedGone());
    } catch (error) {
      if (mounted) setState(() => _error = quickAddError(error));
    }
  }

  Future<void> _add() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final qty = _qty;
    try {
      QuickAddDoc? doc;
      if (_isPick) {
        doc = await _service.addToPick(docNo: _pin.docNo, warehouse: _pin.warehouse, product: widget.product, qty: qty);
      } else {
        final shelf = _pin.shelf!;
        Future<void> save() async => doc = await _service.addToCount(
          docNo: _pin.docNo,
          warehouse: _pin.warehouse,
          product: widget.product,
          qty: qty,
          shelf: shelf,
        );
        // Read again: the count may have moved on while this was open.
        final count = await _service.openCount(_pin.docNo);
        if (!mounted) return;
        final stand = shelfStand(count.lines, widget.product, shelf);
        if (stand.onShelf > 0 || stand.unshelved > 0) {
          final added = await confirmShelfAdd(
            context,
            product: widget.product,
            docNo: _pin.docNo,
            warehouse: count.whseCode,
            shelf: shelf,
            stand: stand,
            qty: qty,
            save: save,
          );
          if (!added) {
            if (mounted) setState(() => _busy = false);
            return;
          }
        } else {
          await save();
        }
      }
      if (mounted) Navigator.of(context).pop(PinnedAdded(doc!, qty));
    } on DocumentNotOpen {
      if (mounted) Navigator.of(context).pop(PinnedGone());
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = quickAddError(error);
        });
      }
    }
  }

  String get _standing {
    if (_pick case final pick?) {
      final have = pickQtyOf(pick.lines, widget.product);
      return have == 0 ? 'not in this pick yet' : '${quickQty(have)} in this pick';
    }
    if (_count case final count?) {
      final stand = shelfStand(count.lines, widget.product, _pin.shelf!);
      return stand.onShelf == 0 ? 'not on shelf ${_pin.shelf} yet' : 'on shelf ${_pin.shelf}: ${quickQty(stand.onShelf)}';
    }
    return 'checking…';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final warehouses = ref.watch(warehousesProvider(widget.session.companyId)).valueOrNull ?? const [];
    final code = _pick?.whseCode ?? _count?.whseCode ?? _pin.warehouse;
    final name = warehouses.where((w) => w.code == code).map((w) => w.description).firstOrNull;
    final items = _pick?.lines.length ?? _count?.lines.length ?? _pin.itemCount;
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: t.warningBg, borderRadius: BorderRadius.circular(AppRadii.control)),
                    child: Icon(quickAddIcon(_pin.type), color: t.warningFg),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isPick
                              ? 'Add to pick ${_pin.docNo}?'
                              : 'Add to count ${_pin.docNo} · ${_pin.shelf}?',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '$code${name == null ? '' : ' · $name'} · $items ${items == 1 ? 'item' : 'items'}',
                          style: TextStyle(color: t.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AppCard(
                padding: const EdgeInsets.all(10),
                child: QuickAddProductHeader(
                  product: widget.product,
                  detail: '# ${widget.product.productCode} · $_standing',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  QtyStepper(qty: _qty, min: 1, onChanged: (qty) => setState(() => _qty = qty)),
                  const SizedBox(width: 10),
                  Expanded(child: Text('Qty to add', style: TextStyle(color: t.muted, fontSize: 12))),
                ],
              ),
              if (_error case final error?) ...[
                const SizedBox(height: 10),
                BannerCard(tone: AppTone.danger, title: error),
                if (!_loaded) TextButton(onPressed: _load, child: const Text('Retry')),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => Navigator.of(context).pop(PinnedChange()),
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                      child: const FittedBox(child: Text('Change document')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy || !_loaded ? null : _add,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Add'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
