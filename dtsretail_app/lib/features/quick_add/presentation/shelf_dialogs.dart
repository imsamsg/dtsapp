import 'package:flutter/material.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/app_components.dart';
import '../../product/domain/entities/product.dart';
import '../domain/quick_add.dart';
import 'quick_add_widgets.dart';

/// Asks for a shelf number. Null when cancelled.
Future<String?> askShelfNumber(BuildContext context) =>
    showDialog<String>(context: context, builder: (_) => const _ShelfNumberDialog());

class _ShelfNumberDialog extends StatefulWidget {
  const _ShelfNumberDialog();

  @override
  State<_ShelfNumberDialog> createState() => _ShelfNumberDialogState();
}

class _ShelfNumberDialogState extends State<_ShelfNumberDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _done() {
    final shelf = shelfNumber(_controller.text);
    if (shelf.isNotEmpty) Navigator.of(context).pop(shelf);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('New shelf'),
    content: TextField(
      key: const Key('shelf_number'),
      controller: _controller,
      autofocus: true,
      textCapitalization: TextCapitalization.characters,
      decoration: const InputDecoration(hintText: 'Shelf number'),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _done(),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
      TextButton(
        onPressed: shelfNumber(_controller.text).isEmpty ? null : _done,
        child: const Text('Use shelf'),
      ),
    ],
  );
}

/// Confirms adding to a shelf that already has the product, or to a product
/// counted without a shelf. [save] runs on confirm; the number then counts up.
/// True once added.
Future<bool> confirmShelfAdd(
  BuildContext context, {
  required Product product,
  required String docNo,
  required String warehouse,
  required String shelf,
  required ShelfStand stand,
  required double qty,
  required Future<void> Function() save,
}) async {
  final added = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ShelfAddDialog(
      product: product,
      docNo: docNo,
      warehouse: warehouse,
      shelf: shelf,
      stand: stand,
      qty: qty,
      save: save,
    ),
  );
  return added ?? false;
}

class _ShelfAddDialog extends StatefulWidget {
  const _ShelfAddDialog({
    required this.product,
    required this.docNo,
    required this.warehouse,
    required this.shelf,
    required this.stand,
    required this.qty,
    required this.save,
  });

  final Product product;
  final String docNo;
  final String warehouse;
  final String shelf;
  final ShelfStand stand;
  final double qty;
  final Future<void> Function() save;

  @override
  State<_ShelfAddDialog> createState() => _ShelfAddDialogState();
}

class _ShelfAddDialogState extends State<_ShelfAddDialog> with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
  bool _saving = false;
  bool _saved = false;
  String? _error;

  double get _now => widget.stand.onShelf + widget.stand.unshelved;
  double get _after => _now + widget.qty;

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.save();
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = quickAddError(error);
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() => _saved = true);
    if (!MediaQuery.disableAnimationsOf(context)) await _animation.forward();
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unshelved = widget.stand.unshelved;
    return PopScope(
      canPop: !_saving,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.stand.onShelf > 0 ? 'Already on shelf ${widget.shelf}' : 'Counted without a shelf',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 2),
              Text(
                '${widget.docNo} · ${widget.warehouse} · shelf ${widget.shelf}',
                style: TextStyle(color: t.muted, fontSize: 13),
              ),
              const SizedBox(height: 12),
              QuickAddProductHeader(product: widget.product, detail: '# ${widget.product.productCode}'),
              if (unshelved > 0) ...[
                const SizedBox(height: 12),
                BannerCard(
                  tone: AppTone.warning,
                  title: '${quickQty(unshelved)} counted with no shelf',
                  message: 'They move to shelf ${widget.shelf} with this add.',
                ),
              ],
              const SizedBox(height: 14),
              AnimatedBuilder(
                animation: _animation,
                builder: (context, _) {
                  final roll = const Interval(0, .5, curve: Curves.easeOut).transform(_animation.value);
                  final pop = const Interval(.1, .5, curve: Curves.elasticOut).transform(_animation.value);
                  final shown = _saved ? (_now + widget.qty * roll).roundToDouble() : _after;
                  Widget figure(String label, String value, Color color) => Column(
                    children: [
                      Text(label, style: TextStyle(color: t.muted, fontSize: 11, fontWeight: FontWeight.w600)),
                      Text(value, style: TextStyle(color: color, fontSize: 30, fontWeight: FontWeight.w800)),
                    ],
                  );
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      figure('NOW', quickQty(_now), t.muted),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Icon(Icons.arrow_forward_rounded, color: t.muted),
                      ),
                      figure('AFTER', quickQty(roll >= 1 ? _after : shown), t.successFg),
                      const SizedBox(width: 6),
                      Transform.scale(
                        scale: _saved ? 1 + pop * .35 : 1,
                        child: StatusPill(label: '+${quickQty(widget.qty)}', tone: AppTone.success),
                      ),
                    ],
                  );
                },
              ),
              if (_error case final error?) ...[
                const SizedBox(height: 10),
                BannerCard(tone: AppTone.danger, title: error),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving ? null : () => Navigator.of(context).pop(false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _confirm,
                      child: FittedBox(child: Text('Add ${quickQty(widget.qty)} to ${widget.shelf}')),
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
