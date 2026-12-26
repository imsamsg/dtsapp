import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/services/barcode_scanner_service.dart';
import '../../../core/widgets/app_error_view.dart';
import '../../../shared/warehouse/current_warehouse.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/app_page_scaffold.dart';
import '../../../shared/widgets/panel_columns.dart';
import '../../../shared/widgets/qty_stepper.dart';
import '../../../shared/widgets/warehouse_picker_sheet.dart';
import '../../authentication/domain/entities/auth_session.dart';
import '../../authentication/presentation/providers/auth_providers.dart';
import '../data/receive_repository.dart';
import '../domain/receive_models.dart';
import 'document_photo.dart';
import 'receive_review_sheet.dart';
import 'scan_review_page.dart';

/// Tick off what arrived against one supplier's open order lines.
class ReceivePage extends ConsumerStatefulWidget {
  const ReceivePage({super.key, required this.suppCode});

  final String suppCode;

  @override
  ConsumerState<ReceivePage> createState() => _ReceivePageState();
}

class _ReceivePageState extends ConsumerState<ReceivePage> {
  final Map<String, double> _received = {};
  final _docNo = TextEditingController();
  String? _message;
  bool _busy = false;

  /// Set once the receipt exists, so a retry resumes it instead of receiving twice.
  String? _receiveId;
  bool _approved = false;

  @override
  void dispose() {
    _docNo.dispose();
    super.dispose();
  }

  /// Nothing above the outstanding quantity can be received here.
  void _setQty(PoLine line, double qty) =>
      setState(() => _received[line.key] = qty.clamp(0, line.outstandingQty).toDouble());

  Future<void> _scan(List<PoLine> lines) async {
    final code = await ref.read(barcodeScannerServiceProvider).scan(context);
    if (code == null || !mounted) return;
    final matches = lines.where((l) => l.matches(code) && l.lockedBy == null);
    final open = matches.where((l) => (_received[l.key] ?? 0) < l.outstandingQty).firstOrNull;
    setState(() {
      _message = matches.isEmpty
          ? '$code is not on an open order from this supplier.'
          : open == null
          ? '$code is already fully ticked off.'
          : null;
    });
    if (open != null) _setQty(open, (_received[open.key] ?? 0) + 1);
  }

  Future<void> _scanDocument(List<PoLine> lines) async {
    final DocumentPhoto? photo;
    try {
      photo = await ref.read(documentPhotoProvider)(context);
    } catch (error) {
      // Camera or gallery access refused.
      if (mounted) setState(() => _message = 'Could not get a photo: $error');
      return;
    }
    if (photo == null || !mounted) return;
    // shortcut: the server keeps Spring's 1 MB upload limit; raise it there if sharper photos are needed.
    if (photo.bytes.length > 1024 * 1024) {
      setState(() => _message = 'That photo is too large. Take it again closer to the page.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final scanned = await ref.read(receiveRepositoryProvider).scanDocument(photo.bytes, photo.name);
      if (!mounted) return;
      setState(() => _busy = false);
      if (scanned.isEmpty) {
        setState(() => _message = 'No item lines were found. Retake the photo flat and in good light.');
        return;
      }
      final quantities = await Navigator.of(context).push<Map<String, double>>(
        MaterialPageRoute(builder: (_) => ScanReviewPage(scanned: scanned, orderLines: lines)),
      );
      if (quantities == null || !mounted) return;
      for (final line in lines) {
        final qty = quantities[line.key];
        if (qty != null) _setQty(line, qty);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = 'Could not read the document: $error';
        });
      }
    }
  }

  Future<void> _review(AuthSession session, List<PoLine> lines) async {
    final picked = [for (final l in lines) if ((_received[l.key] ?? 0) > 0) l];
    if (picked.isEmpty) {
      setState(() => _message = 'Enter a received quantity first.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final PoTerms terms;
    try {
      final repo = ref.read(receiveRepositoryProvider);
      final all = await Future.wait([
        for (final (docNo, subDocNo) in {for (final l in picked) (l.docNo, l.subDocNo)})
          repo.terms(session.companyId, session.branchId, docNo, subDocNo),
      ]);
      // One receipt has one currency, rate and tax.
      if (all.toSet().length > 1 || {for (final l in picked) l.gstRate}.length > 1) {
        throw 'These orders differ in currency, rate or tax. Receive them separately.';
      }
      terms = all.first;
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = '$error';
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);

    final warehouse = ref.read(currentWarehouseProvider) ?? picked.first.warehouse;
    final choice = await showModalBottomSheet<ReceiveChoice>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ReceiveReviewSheet(
        lines: lines,
        received: _received,
        currCode: terms.currCode,
        initialRate: picked.first.gstRate,
        initialWarehouse: warehouse,
        pickWarehouse: (current) => _pickWarehouse(session, current),
      ),
    );
    if (choice == null || !mounted) return;

    await _submit(
      session,
      () => buildReceivePayload(
        companyId: session.companyId,
        branchId: session.branchId,
        suppCode: widget.suppCode,
        warehouseCode: choice.warehouse,
        currCode: terms.currCode,
        exchRate: terms.exchRate,
        gstCode: terms.gstCode,
        supplierDocNo: _docNo.text.trim(),
        date: DateTime.now(),
        totals: ReceiveTotals(lines, _received, choice.gstRate),
        received: _received,
      ),
    );
  }

  Future<String?> _pickWarehouse(AuthSession session, String? current) async {
    String? picked;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => WarehousePickerSheet(
        companyId: session.companyId,
        branchId: session.branchId,
        title: 'Receive into',
        confirmLabel: 'Use warehouse',
        initialCode: current,
        onWarehouseSelected: (code) => picked = code,
      ),
    );
    return picked;
  }

  Future<void> _submit(AuthSession session, Map<String, dynamic> Function() payload) async {
    final repo = ref.read(receiveRepositoryProvider);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      _receiveId ??= await repo.create(payload(), session.loginId);
      if (!_approved) {
        await repo.approve(session.companyId, session.branchId, _receiveId!, session.loginId);
        _approved = true;
      }
      await repo.updateStock(session.companyId, session.branchId, _receiveId!, session.loginId);
      ref.invalidate(outstandingLinesProvider);
      ref.invalidate(suppliersToReceiveProvider);
      if (!mounted) return;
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

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    final session = auth.session;
    final query = (companyId: session.companyId, branchId: session.branchId, suppCode: widget.suppCode);
    final async = ref.watch(outstandingLinesProvider(query));
    final lines = async.asData?.value ?? const <PoLine>[];
    final t = context.tokens;

    return AppPageScaffold(
      currentPath: '/receive',
      eyebrow: widget.suppCode,
      title: 'Receive stock',
      showBack: true,
      showWarehouse: false,
      bottomBar: lines.isEmpty
          ? null
          : _busy
          ? const Center(heightFactor: 1.5, child: CircularProgressIndicator())
          : _receiveId != null
          ? FilledButton(onPressed: () => _submit(session, () => const {}), child: const Text('Retry'))
          : FilledButton(onPressed: () => _review(session, lines), child: const Text('Review receipt')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorView(
          message: '$error',
          onRetry: () => ref.invalidate(outstandingLinesProvider(query)),
        ),
        data: (lines) => IgnorePointer(
          ignoring: _busy || _receiveId != null,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (_message != null) ...[
                BannerCard(tone: AppTone.warning, icon: Icons.info_outline_rounded, title: _message!),
                const SizedBox(height: 12),
              ],
              PanelColumns(
                left: [
                  TextField(controller: _docNo, decoration: const InputDecoration(labelText: 'Supplier document no.')),
                ],
                right: [
                  OutlinedButton.icon(
                    onPressed: () => _scanDocument(lines),
                    icon: const Icon(Icons.document_scanner_outlined),
                    label: const Text('Scan supplier document'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TintedButton(label: 'Scan item', icon: Icons.qr_code_scanner_rounded, onPressed: () => _scan(lines)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TintedButton(
                      label: 'All arrived',
                      icon: Icons.done_all_rounded,
                      onPressed: () => setState(() {
                        for (final l in lines) {
                          if (l.lockedBy == null) _received[l.key] = l.outstandingQty;
                        }
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              CardGrid(
                children: [
                  for (final line in lines)
                    AppCard(
                      key: ValueKey(line.key),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(line.description, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('${line.docNo} · ${line.prodCode}', style: TextStyle(color: t.muted, fontSize: 12)),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text('Due ${line.outstandingQty.toStringAsFixed(0)}',
                                    style: const TextStyle(fontWeight: FontWeight.w600)),
                              ),
                              if (line.lockedBy != null)
                                StatusPill(label: 'Held by ${line.lockedBy}', tone: AppTone.warning)
                              else if ((_received[line.key] ?? 0) == line.outstandingQty)
                                const StatusPill(label: 'Complete', tone: AppTone.success),
                            ],
                          ),
                          if (line.lockedBy == null) ...[
                            const SizedBox(height: 8),
                            QtyStepper(qty: _received[line.key] ?? 0, onChanged: (qty) => _setQty(line, qty)),
                          ],
                        ],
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
