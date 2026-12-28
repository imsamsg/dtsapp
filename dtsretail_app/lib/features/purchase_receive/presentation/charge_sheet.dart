import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/app_error_view.dart';
import '../data/receive_repository.dart';
import '../domain/receive_models.dart';

final decimalInput = FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'));
const decimalKeyboard = TextInputType.numberWithOptions(decimal: true);

/// Picks a charge code and its amount. Pops the [InvoiceCharge].
class ChargeSheet extends ConsumerStatefulWidget {
  const ChargeSheet({super.key, required this.companyId, required this.currCode, required this.taken, this.initial});

  final String companyId;
  final String currCode;

  /// Codes already on the invoice. The server keeps one amount per code.
  final Set<String> taken;
  final InvoiceCharge? initial;

  @override
  ConsumerState<ChargeSheet> createState() => _ChargeSheetState();
}

class _ChargeSheetState extends ConsumerState<ChargeSheet> {
  late String? _code = widget.initial?.code;
  late final _amount = TextEditingController(text: widget.initial?.amount.toStringAsFixed(2) ?? '');

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final codes = ref.watch(chargeCodesProvider(widget.companyId));
    final amount = roundMoney(double.tryParse(_amount.text) ?? 0);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: codes.when(
          loading: () => const SizedBox(height: 160, child: Center(child: CircularProgressIndicator())),
          error: (error, _) =>
              AppErrorView(message: '$error', onRetry: () => ref.invalidate(chargeCodesProvider(widget.companyId))),
          data: (codes) {
            final free = [
              for (final c in codes)
                if (c.code == widget.initial?.code || !widget.taken.contains(c.code)) c,
            ];
            final picked = free.where((c) => c.code == _code).firstOrNull;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.initial == null ? 'Add charge' : 'Edit charge',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                if (free.isEmpty)
                  Text(
                    codes.isEmpty ? 'No charge codes are set up yet.' : 'Every charge code is already on this invoice.',
                  )
                else ...[
                  DropdownButtonFormField<String>(
                    key: const Key('charge_code'),
                    initialValue: picked?.code,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Charge code'),
                    items: [
                      for (final c in free)
                        DropdownMenuItem(
                          value: c.code,
                          child: Text(
                            c.description == c.code ? c.code : '${c.code} · ${c.description}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (code) => setState(() => _code = code),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('charge_amount'),
                    controller: _amount,
                    keyboardType: decimalKeyboard,
                    inputFormatters: [decimalInput],
                    decoration: InputDecoration(labelText: 'Amount', prefixText: '${widget.currCode} '),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: picked == null || amount <= 0
                        ? null
                        : () => Navigator.of(
                            context,
                          ).pop(InvoiceCharge(code: picked.code, description: picked.description, amount: amount)),
                    child: Text(widget.initial == null ? 'Add charge' : 'Save charge'),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
