import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_theme.dart';
import '../../core/storage/remembered_warehouse_storage.dart';
import '../warehouse/warehouse.dart';
import '../warehouse/warehouse_providers.dart';
import 'app_components.dart';

/// Warehouse chooser sheet. Defaults match the "start a document" flow
/// (remembered code, then branch match, then first); the header switcher passes
/// [allowAll] and [initialCode] to filter list screens instead.
class WarehousePickerSheet extends ConsumerStatefulWidget {
  const WarehousePickerSheet({
    super.key,
    required this.companyId,
    required this.branchId,
    required this.onWarehouseSelected,
    this.title = 'Select Warehouse',
    this.confirmLabel = 'Start Count',
    this.allowAll = false,
    this.initialCode,
    this.onAllSelected,
  });

  final String companyId;
  final String branchId;
  final void Function(String whseCode) onWarehouseSelected;
  final String title;
  final String confirmLabel;
  final bool allowAll;
  final String? initialCode;
  final VoidCallback? onAllSelected;

  @override
  ConsumerState<WarehousePickerSheet> createState() =>
      _WarehousePickerSheetState();
}

class _WarehousePickerSheetState extends ConsumerState<WarehousePickerSheet> {
  Warehouse? _selected;
  bool _all = false;

  @override
  void initState() {
    super.initState();
    _all = widget.allowAll && widget.initialCode == null;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final warehousesAsync = ref.watch(warehousesProvider(widget.companyId));
    final rememberedAsync = ref.watch(rememberedWarehouseStorageProvider);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              'One warehouse per document. Changing warehouse refreshes the '
              'available records.',
              style: TextStyle(color: t.muted, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: warehousesAsync.when(
                data: (warehouses) {
                  if (!_all) {
                    _selected ??= _pickDefault(
                      warehouses,
                      widget.initialCode ?? rememberedAsync.asData?.value.read(),
                    );
                  }
                  return ListView(
                    shrinkWrap: true,
                    children: [
                      if (widget.allowAll)
                        _WarehouseTile(
                          title: 'All warehouses',
                          subtitle: 'Show records from every warehouse',
                          selected: _all,
                          onTap: () => setState(() {
                            _all = true;
                            _selected = null;
                          }),
                        ),
                      for (final w in warehouses)
                        _WarehouseTile(
                          title: w.description,
                          subtitle: w.code,
                          selected: !_all && _selected?.code == w.code,
                          onTap: () => setState(() {
                            _all = false;
                            _selected = w;
                          }),
                        ),
                    ],
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => Text('Could not load warehouses: $error'),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: (_selected == null && !_all) ? null : _confirm,
              child: Text(widget.confirmLabel),
            ),
            const SizedBox(height: 10),
            TintedButton(
              label: 'Cancel',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }

  Warehouse? _pickDefault(List<Warehouse> warehouses, String? rememberedCode) {
    if (warehouses.isEmpty) return null;
    if (rememberedCode != null) {
      for (final w in warehouses) {
        if (w.code == rememberedCode) return w;
      }
    }
    for (final w in warehouses) {
      if (w.branchCode == widget.branchId) return w;
    }
    return warehouses.first;
  }

  Future<void> _confirm() async {
    final navigator = Navigator.of(context);
    if (_all) {
      navigator.pop();
      widget.onAllSelected?.call();
      return;
    }
    final selected = _selected!;
    final storage = await ref.read(rememberedWarehouseStorageProvider.future);
    await storage.save(selected.code);
    if (!mounted) return;
    navigator.pop();
    widget.onWarehouseSelected(selected.code);
  }
}

class _WarehouseTile extends StatelessWidget {
  const _WarehouseTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        selected: selected,
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: selected ? t.tint : t.bg,
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Icon(
                Icons.warehouse_outlined,
                color: selected ? t.primary : t.muted,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: t.muted, fontSize: 12)),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.check_circle_outline_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? t.primary : t.muted,
            ),
          ],
        ),
      ),
    );
  }
}
