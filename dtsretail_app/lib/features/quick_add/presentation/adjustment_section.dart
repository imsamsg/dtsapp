import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/warehouse/current_warehouse.dart';
import '../../../shared/warehouse/warehouse.dart';
import '../../../shared/warehouse/warehouse_providers.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/qty_stepper.dart';
import '../../authentication/domain/entities/auth_session.dart';
import '../../product/domain/entities/product.dart';
import '../domain/quick_add.dart';
import '../domain/stock_adjustment.dart';
import 'quick_add_providers.dart';
import 'quick_add_sheet.dart';
import 'quick_add_widgets.dart';

/// The stock adjustment part of the Quick Add sheet: one product, saved as a
/// draft or approved. A product already in a draft edits that draft.
class AdjustmentSection extends ConsumerStatefulWidget {
  const AdjustmentSection({super.key, required this.session, required this.product, required this.onWarehouse});

  final AuthSession session;
  final Product product;
  final ValueChanged<String?> onWarehouse;

  @override
  ConsumerState<AdjustmentSection> createState() => _AdjustmentSectionState();
}

class _AdjustmentSectionState extends ConsumerState<AdjustmentSection> {
  late final _api = ref.read(stockAdjustmentApiProvider);

  bool _checked = false;
  AdjustmentDraft? _draft;
  String? _warehouse;
  AdjustmentContext? _context;

  /// The warehouse [_context] was asked for.
  String? _contextFor;
  AdjustMode _mode = AdjustMode.decrease;
  bool _modeChosen = false;
  String? _reason;
  double _qty = 1;
  bool _busy = false;
  String? _error;

  Product get _product => widget.product;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  bool _isProduct(AdjustmentLine line) =>
      line.productCode == _product.productCode &&
      (line.productTypeCode.isEmpty || line.productTypeCode == _product.productTypeCode);

  /// Looks for a draft that already has the product.
  Future<void> _check() async {
    setState(() => _error = null);
    try {
      final drafts = await _api.drafts(
        companyId: widget.session.companyId,
        branchId: widget.session.branchId,
        productCode: _product.productCode,
        productTypeCode: _product.productTypeCode,
      );
      if (!mounted) return;
      final draft = drafts.where((d) => d.lines.any(_isProduct)).firstOrNull;
      setState(() {
        _checked = true;
        _draft = draft;
        if (draft != null) {
          final line = draft.lines.firstWhere(_isProduct);
          _warehouse = draft.warehouse;
          _mode = line.mode;
          _modeChosen = true;
          _reason = draft.reason;
          _qty = line.quantity < 1 ? 1 : line.quantity;
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = quickAddError(error));
    }
  }

  Future<void> _loadContext(String warehouse) async {
    _contextFor = warehouse;
    try {
      final loaded = await _api.context(
        companyId: widget.session.companyId,
        warehouseCode: warehouse,
        productCode: _product.productCode,
        productTypeCode: _product.productTypeCode,
      );
      if (!mounted || _contextFor != warehouse) return;
      setState(() {
        _context = loaded;
        _error = null;
        _reason ??= loaded.reasons.firstOrNull?.code;
        _followReason();
      });
    } catch (error) {
      if (mounted && _contextFor == warehouse) setState(() => _error = quickAddError(error));
    }
  }

  /// A reason suggests a direction, until one is picked by hand.
  void _followReason() {
    if (_modeChosen) return;
    final reason = _context?.reasons.where((r) => r.code == _reason).firstOrNull;
    _mode = reason?.defaultMode ?? _mode;
  }

  AdjustmentRequest _request({required bool draft}) {
    final old = _draft;
    final line = AdjustmentLine(
      productCode: _product.productCode,
      productTypeCode: _product.productTypeCode,
      mode: _mode,
      quantity: _qty,
    );
    return AdjustmentRequest(
      companyId: widget.session.companyId,
      branchId: widget.session.branchId,
      warehouseCode: _warehouse!,
      reason: _reason!,
      draft: draft,
      docDate: old?.docDate,
      reference: old?.reference,
      remarks: old?.remarks,
      // An update replaces the lines, so any others the draft has stay.
      lines: old == null ? [line] : [for (final l in old.lines) _isProduct(l) ? line : l],
    );
  }

  Future<void> _run(Future<QuickAddDone> Function() save) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final done = await save();
      if (mounted) Navigator.of(context).pop(done);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = quickAddError(error);
        });
      }
    }
  }

  Future<void> _saveDraft() => _run(() async {
    final old = _draft;
    if (old == null) {
      final result = await _api.create(_request(draft: true));
      return QuickAddDone('Added ${quickQty(_qty)} to ${result.docNo}', 'Saved as draft');
    }
    final result = await _api.update(old.docNo, _request(draft: true));
    return QuickAddDone('Draft ${result.docNo} updated', '${_mode.label} ${quickQty(_qty)}');
  });

  Future<void> _approve() async {
    final t = context.tokens;
    final ok = await showAppDialog<bool>(
      context,
      icon: Icons.task_alt_rounded,
      tone: AppTone.success,
      title: 'Approve adjustment?',
      message: '${_mode.label} ${quickQty(_qty)} of ${_product.productTitle} in $_warehouse. '
          'An approved adjustment can no longer be changed here.',
      actions: [
        Builder(
          builder: (c) => FilledButton(
            key: const Key('confirm_approve'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.success),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Approve'),
          ),
        ),
        Builder(
          builder: (c) => OutlinedButton(
            onPressed: () => Navigator.of(c).pop(false),
            style: OutlinedButton.styleFrom(foregroundColor: t.primary),
            child: const Text('Cancel'),
          ),
        ),
      ],
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      final old = _draft;
      if (old == null) {
        final result = await _api.create(_request(draft: false));
        return QuickAddDone('Added ${quickQty(_qty)} to ${result.docNo}', 'Approved');
      }
      await _api.update(old.docNo, _request(draft: true));
      final result = await _api.approve(
        old.docNo,
        companyId: widget.session.companyId,
        branchId: widget.session.branchId,
      );
      return QuickAddDone('${result.docNo} approved', '${_mode.label} ${quickQty(_qty)}');
    });
  }

  Future<void> _discard() async {
    final draft = _draft!;
    final ok = await showAppDialog<bool>(
      context,
      icon: Icons.delete_outline_rounded,
      tone: AppTone.danger,
      title: 'Discard draft ${draft.docNo}?',
      message: 'This cannot be undone.',
      actions: [
        Builder(
          builder: (c) => FilledButton(
            key: const Key('confirm_discard'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Discard'),
          ),
        ),
        Builder(
          builder: (c) => OutlinedButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancel')),
        ),
      ],
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      await _api.delete(draft.docNo, companyId: widget.session.companyId, branchId: widget.session.branchId);
      return QuickAddDone('Draft ${draft.docNo} discarded', _product.productTitle);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final offered = activeWarehouses(ref.watch(warehousesProvider(widget.session.companyId)).valueOrNull ?? const []);
    final draft = _draft;
    if (!_checked) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: _error == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  BannerCard(tone: AppTone.danger, title: _error!),
                  TextButton(onPressed: _check, child: const Text('Retry')),
                ],
              ),
      );
    }
    _warehouse ??= defaultWarehouse(offered, [ref.watch(currentWarehouseProvider)], widget.session.branchId);
    final warehouse = _warehouse;
    widget.onWarehouse(warehouse);
    if (warehouse != null && _contextFor != warehouse) {
      _context = null;
      _loadContext(warehouse);
    }
    final loaded = _context;
    final now = loaded?.onHand;
    final after = now == null ? null : now + (_mode == AdjustMode.increase ? _qty : -_qty);
    final reasons = [
      ...?loaded?.reasons,
      if (draft != null && loaded != null && !loaded.reasons.any((r) => r.code == draft.reason))
        AdjustmentReason(code: draft.reason, label: draft.reason),
    ];
    final ready = !_busy && loaded != null && _reason != null && warehouse != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (draft != null) ...[
          const SizedBox(height: 10),
          BannerCard(
            tone: AppTone.warning,
            icon: Icons.info_outline_rounded,
            title: 'Already in adjustment draft (${_draftSummary(draft, reasons)})',
            message: 'You can change its quantity or approve it, but not add it again.',
          ),
        ],
        const QuickAddLabel('Warehouse'),
        _warehouseField(offered, warehouse, now),
        const QuickAddLabel('Direction and quantity'),
        Row(
          children: [
            Expanded(child: _direction(AdjustMode.increase)),
            const SizedBox(width: 8),
            Expanded(child: _direction(AdjustMode.decrease)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            QtyStepper(qty: _qty, min: 1, onChanged: (qty) => setState(() => _qty = qty)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                now == null
                    ? 'Minimum 1'
                    : '${draft == null ? '$warehouse now ${quickQty(now)}' : 'Minimum 1'}\n'
                          '${draft == null ? 'After' : '$warehouse after'}: ${quickQty(after!)}',
                style: TextStyle(color: t.muted, fontSize: 12, height: 1.4),
              ),
            ),
          ],
        ),
        const QuickAddLabel('Reason'),
        DropdownButtonFormField<String>(
          // A field keeps its first value, so start a new one when it changes.
          key: ValueKey('reason_${_reason}_${reasons.length}'),
          initialValue: reasons.any((r) => r.code == _reason) ? _reason : null,
          isExpanded: true,
          hint: const Text('Choose a reason'),
          items: [for (final r in reasons) DropdownMenuItem(value: r.code, child: Text(r.label))],
          onChanged: _busy
              ? null
              : (code) => setState(() {
                  _reason = code;
                  _followReason();
                }),
        ),
        if (_error case final error?) ...[
          const SizedBox(height: 10),
          BannerCard(tone: AppTone.danger, title: error),
          if (loaded == null && warehouse != null)
            TextButton(onPressed: () => setState(() => _contextFor = null), child: const Text('Retry')),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('adj_save_draft'),
                onPressed: ready ? _saveDraft : null,
                icon: const Icon(Icons.save_outlined, size: 18),
                label: FittedBox(child: Text(draft == null ? 'Save draft' : 'Update draft')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                key: const Key('adj_approve'),
                style: FilledButton.styleFrom(backgroundColor: AppColors.success),
                onPressed: ready ? _approve : null,
                icon: const Icon(Icons.task_alt_rounded, size: 18),
                label: const Text('Approve'),
              ),
            ),
          ],
        ),
        if (draft != null)
          TextButton.icon(
            key: const Key('adj_discard'),
            style: TextButton.styleFrom(foregroundColor: t.dangerFg),
            onPressed: _busy ? null : _discard,
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Discard draft'),
          ),
      ],
    );
  }

  String _draftSummary(AdjustmentDraft draft, List<AdjustmentReason> reasons) {
    final reason = reasons.where((r) => r.code == draft.reason).firstOrNull?.label ?? draft.reason;
    final saved = draft.savedAt ?? DateTime.tryParse(draft.docDate ?? '');
    return [draft.warehouse, reason, if (saved != null) DateFormat('d MMM').format(saved)].join(' · ');
  }

  /// A draft keeps its warehouse.
  Widget _warehouseField(List<Warehouse> offered, String? code, double? onHand) {
    final match = offered.where((w) => w.code == code).firstOrNull;
    final field = QuickAddField(
      icon: Icons.warehouse_outlined,
      title: code == null ? 'No active warehouse' : '$code${match == null ? '' : ' · ${match.description}'}',
      subtitle: '${onHand == null ? 'Reading stock…' : 'On hand ${quickQty(onHand)}'} · '
          '${_draft == null ? 'new adjustment' : 'draft ${_draft!.docNo}'}',
      open: _draft == null ? false : null,
    );
    if (_draft != null) return field;
    return PopupMenuButton<String>(
      key: const Key('adj_warehouse'),
      tooltip: 'Choose warehouse',
      enabled: !_busy,
      position: PopupMenuPosition.under,
      onSelected: (value) => setState(() => _warehouse = value),
      itemBuilder: (_) => [
        for (final w in offered) PopupMenuItem(value: w.code, child: Text('${w.code} · ${w.description}')),
      ],
      child: field,
    );
  }

  Widget _direction(AdjustMode mode) {
    final t = context.tokens;
    final selected = mode == _mode;
    final (bg, fg) = !selected
        ? (t.surface, t.muted)
        : mode == AdjustMode.increase
        ? (t.successBg, t.successFg)
        : (t.dangerBg, t.dangerFg);
    return Semantics(
      selected: selected,
      child: OutlinedButton.icon(
        onPressed: _busy
            ? null
            : () => setState(() {
                _mode = mode;
                _modeChosen = true;
              }),
        style: OutlinedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          side: BorderSide(color: selected ? fg : t.border, width: 1.5),
        ),
        icon: Icon(mode == AdjustMode.increase ? Icons.add_rounded : Icons.remove_rounded, size: 18),
        label: Text(mode.label),
      ),
    );
  }
}
