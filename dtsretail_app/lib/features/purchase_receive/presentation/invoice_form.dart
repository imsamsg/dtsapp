import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/app_components.dart';
import '../../../shared/widgets/panel_columns.dart';
import '../../../shared/widgets/warehouse_picker_sheet.dart';
import '../../pos_shift/presentation/shift_format.dart';
import '../data/receive_repository.dart';
import '../domain/receive_models.dart';
import 'charge_sheet.dart';

/// First step: what the supplier's invoice says, before any item is added.
class InvoiceForm extends ConsumerStatefulWidget {
  const InvoiceForm({
    super.key,
    required this.supplier,
    required this.terms,
    required this.initialWarehouse,
    required this.initial,
    required this.hasItems,
    required this.onDone,
    this.scanned,
  });

  /// What a scanned invoice says, to start the fields with. The user checks it.
  final ScannedAmounts? scanned;

  final SupplierKey supplier;
  final SupplierTerms terms;
  final String? initialWarehouse;

  /// Set when coming back to change the invoice.
  final SupplierInvoice? initial;

  /// Items are priced in the invoice currency, so it is fixed once there are any.
  final bool hasItems;
  final ValueChanged<SupplierInvoice> onDone;

  @override
  ConsumerState<InvoiceForm> createState() => _InvoiceFormState();
}

/// The amounts read from a scanned invoice; any can be missing.
typedef ScannedAmounts = ({String number, DateTime? date, double? subTotal, double? gst});

class _InvoiceFormState extends ConsumerState<InvoiceForm> {
  late final _number = TextEditingController(text: widget.initial?.number ?? widget.scanned?.number);
  late final _subTotal = TextEditingController(
    text: (widget.initial?.subTotal ?? widget.scanned?.subTotal)?.toStringAsFixed(2),
  );
  late final _gst = TextEditingController(
    text: (widget.initial?.gst ?? widget.scanned?.gst ?? (widget.scanned?.subTotal == null ? 0 : null))?.toStringAsFixed(2),
  );
  late final _rate = TextEditingController(text: widget.initial?.exchRate.toStringAsFixed(4));
  late DateTime _date = widget.initial?.date ?? _scannedDate ?? DateTime.now();

  /// Not in the future, and not older than the date picker allows.
  DateTime? get _scannedDate {
    final date = widget.scanned?.date;
    final now = DateTime.now();
    if (date == null || date.isAfter(now) || date.year < now.year - 2) return null;
    return date;
  }
  late String? _warehouse = widget.initial?.warehouse ?? widget.initialWarehouse;
  late String? _currency = widget.initial?.currCode ?? widget.terms.currencies.firstOrNull;
  late double? _gstRate = widget.initial == null ? widget.terms.gstRate : widget.initial!.gstRate;
  late List<InvoiceCharge> _charges = widget.initial?.charges ?? const [];
  bool _loadingRate = false;

  /// Errors on empty fields wait until the user tries to go on.
  bool _tried = false;

  bool get _isForeign => _currency != widget.terms.localCurrency;
  double get _subTotalValue => roundMoney(double.tryParse(_subTotal.text) ?? 0);
  double get _gstValue => roundMoney(double.tryParse(_gst.text) ?? 0);
  double get _autoGst => SupplierInvoice.autoGst(_subTotalValue, _gstRate ?? 0);
  bool get _gstAllowed => SupplierInvoice.isGstAllowed(_gstValue, _subTotalValue, _gstRate ?? 0);
  double get _exchRate => _isForeign ? double.tryParse(_rate.text) ?? 0 : 1;

  @override
  void initState() {
    super.initState();
    if (widget.initial == null) _loadRate();
    // A subtotal read without GST: work the GST out, as when it is typed.
    if (widget.initial == null && widget.scanned?.subTotal != null && widget.scanned?.gst == null) {
      _gst.text = _autoGst.toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    for (final c in [_number, _subTotal, _gst, _rate]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadRate() async {
    final currency = _currency;
    _rate.clear();
    if (currency == null || !_isForeign) {
      _loadingRate = false;
      return;
    }
    _loadingRate = true;
    double? rate;
    try {
      rate = await ref.read(receiveRepositoryProvider).exchangeRate(widget.supplier.companyId, currency);
    } catch (_) {
      // The user types the rate instead.
    }
    if (!mounted || currency != _currency) return;
    setState(() {
      _loadingRate = false;
      if (rate != null && _rate.text.isEmpty) _rate.text = rate.toStringAsFixed(4);
    });
  }

  void _recalculateGst() => setState(() => _gst.text = _autoGst.toStringAsFixed(2));

  Future<void> _editCharge([int? index]) async {
    final charge = await showModalBottomSheet<InvoiceCharge>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ChargeSheet(
        companyId: widget.supplier.companyId,
        currCode: _currency ?? '',
        taken: {for (final c in _charges) c.code},
        initial: index == null ? null : _charges[index],
      ),
    );
    if (charge == null || !mounted) return;
    setState(() => _charges = index == null ? [..._charges, charge] : ([..._charges]..[index] = charge));
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(now) ? now : _date,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
    );
    if (date != null && mounted) setState(() => _date = date);
  }

  Future<void> _pickWarehouse() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => WarehousePickerSheet(
      companyId: widget.supplier.companyId,
      branchId: widget.supplier.branchId,
      title: 'Receive into',
      confirmLabel: 'Use warehouse',
      initialCode: _warehouse,
      onWarehouseSelected: (code) => setState(() => _warehouse = code),
    ),
  );

  void _next() {
    setState(() => _tried = true);
    if (_number.text.trim().isEmpty ||
        _warehouse == null ||
        _currency == null ||
        _gstRate == null ||
        _subTotalValue <= 0 ||
        !_gstAllowed ||
        _exchRate <= 0) {
      return;
    }
    widget.onDone(
      SupplierInvoice(
        number: _number.text.trim(),
        date: _date,
        warehouse: _warehouse!,
        currCode: _currency!,
        exchRate: _exchRate,
        gstRate: _gstRate!,
        subTotal: _subTotalValue,
        gst: _gstValue,
        charges: _charges,
      ),
    );
  }

  String? _required(bool missing, String message) => _tried && missing ? message : null;

  static String _percent(double rate) => '${rate == rate.roundToDouble() ? rate.toStringAsFixed(0) : rate}%';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final money = '${_currency ?? ''} ';
    final charges = SupplierInvoice.totalOf(_charges);
    final gstRates = ({...widget.terms.gstRates, ?_gstRate}.toList()..sort());
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              PanelColumns(
                left: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionHeading('Supplier invoice'),
                        if (widget.scanned != null && widget.initial == null) ...[
                          const SizedBox(height: 10),
                          const BannerCard(
                            key: Key('invoice_scanned'),
                            tone: AppTone.info,
                            icon: Icons.document_scanner_outlined,
                            title: 'Filled in from the scanned invoice. Check each amount, then go on to the items.',
                          ),
                        ],
                        const SizedBox(height: 14),
                        TextField(
                          key: const Key('invoice_no'),
                          controller: _number,
                          textCapitalization: TextCapitalization.characters,
                          decoration: InputDecoration(
                            labelText: 'Invoice no.',
                            errorText: _required(_number.text.trim().isEmpty, 'Enter the invoice number'),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 12),
                        _PickField(
                          label: 'Invoice date',
                          value: formatDay(_date),
                          icon: Icons.calendar_today_outlined,
                          onTap: _pickDate,
                        ),
                        const SizedBox(height: 12),
                        _PickField(
                          label: 'Receive into',
                          value: _warehouse ?? '',
                          icon: Icons.warehouse_outlined,
                          errorText: _required(_warehouse == null, 'Choose a warehouse'),
                          onTap: _pickWarehouse,
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          key: const Key('currency'),
                          initialValue: _currency,
                          decoration: InputDecoration(
                            labelText: 'Invoice currency',
                            helperText: widget.hasItems ? 'Remove the items to change the currency' : null,
                          ),
                          items: [
                            for (final currency in {...widget.terms.currencies, ?_currency})
                              DropdownMenuItem(value: currency, child: Text(currency)),
                          ],
                          onChanged: widget.hasItems
                              ? null
                              : (currency) => setState(() {
                                  _currency = currency;
                                  _loadRate();
                                }),
                        ),
                        if (_isForeign) ...[
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('exchange_rate'),
                            controller: _rate,
                            keyboardType: decimalKeyboard,
                            inputFormatters: [decimalInput],
                            decoration: InputDecoration(
                              labelText: 'Exchange rate',
                              helperText: _loadingRate
                                  ? 'Loading the rate…'
                                  : '${widget.terms.localCurrency} for 1 $_currency. Used for stock cost only.',
                              errorText: _required(!_loadingRate && _exchRate <= 0, 'Enter the exchange rate'),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                right: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionHeading('Amounts'),
                        const SizedBox(height: 14),
                        TextField(
                          key: const Key('sub_total'),
                          controller: _subTotal,
                          keyboardType: decimalKeyboard,
                          inputFormatters: [decimalInput],
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                          decoration: InputDecoration(
                            labelText: 'Subtotal',
                            prefixText: money,
                            helperText: 'Goods only, before GST and charges',
                            errorText: _required(_subTotalValue <= 0, 'Enter the invoice subtotal'),
                          ),
                          onChanged: (_) => _recalculateGst(),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 112,
                              child: DropdownButtonFormField<double>(
                                key: const Key('gst_rate'),
                                initialValue: _gstRate,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: 'GST',
                                  errorText: _required(_gstRate == null, 'Choose'),
                                ),
                                items: [
                                  for (final rate in gstRates)
                                    DropdownMenuItem(value: rate, child: Text(_percent(rate))),
                                ],
                                onChanged: (rate) {
                                  _gstRate = rate;
                                  _recalculateGst();
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                key: const Key('gst_amount'),
                                controller: _gst,
                                keyboardType: decimalKeyboard,
                                inputFormatters: [decimalInput],
                                decoration: InputDecoration(
                                  labelText: 'GST amount',
                                  prefixText: money,
                                  helperMaxLines: 2,
                                  helperText: _gstValue == _autoGst
                                      ? 'Calculated. Adjust by up to ${SupplierInvoice.gstTolerance.toStringAsFixed(2)}.'
                                      : 'Calculated: ${_autoGst.toStringAsFixed(2)}',
                                  errorMaxLines: 3,
                                  errorText: _gstAllowed
                                      ? null
                                      : 'Must be within ${SupplierInvoice.gstTolerance.toStringAsFixed(2)} '
                                            'of ${_autoGst.toStringAsFixed(2)}',
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Text('Charges', style: TextStyle(color: t.muted, fontWeight: FontWeight.w600)),
                            ),
                            TextButton.icon(
                              onPressed: _editCharge,
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Add charge'),
                            ),
                          ],
                        ),
                        for (final (index, charge) in _charges.indexed)
                          InkWell(
                            onTap: () => _editCharge(index),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(charge.description, maxLines: 1, overflow: TextOverflow.ellipsis),
                                ),
                                Text(
                                  formatAmount(charge.amount),
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                IconButton(
                                  tooltip: 'Remove ${charge.description}',
                                  icon: Icon(Icons.close_rounded, size: 20, color: t.muted),
                                  onPressed: () => setState(() => _charges = [..._charges]..removeAt(index)),
                                ),
                              ],
                            ),
                          ),
                        const Divider(height: 24),
                        Row(
                          children: [
                            const Expanded(
                              child: Text('Invoice total', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                            ),
                            Text(
                              '$money${formatAmount(roundMoney(_subTotalValue + _gstValue + charges))}',
                              key: const Key('invoice_total'),
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: FilledButton(
            onPressed: _next,
            child: Text(widget.initial == null ? 'Next: add items' : 'Save and go to items'),
          ),
        ),
      ],
    );
  }
}

/// Looks like a text field, opens a picker.
class _PickField extends StatelessWidget {
  const _PickField({required this.label, required this.value, required this.icon, required this.onTap, this.errorText});

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;
  final String? errorText;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(AppRadii.control),
    child: InputDecorator(
      isEmpty: value.isEmpty,
      decoration: InputDecoration(labelText: label, suffixIcon: Icon(icon), errorText: errorText),
      child: Text(value),
    ),
  );
}
