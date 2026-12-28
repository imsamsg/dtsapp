import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/empty_results_view.dart';
import '../../data/datasource/remote/product_filter_remote_datasource.dart';
import '../../domain/entities/product_filter.dart';
import '../providers/product_filter_providers.dart';

/// Wraps the choice so that picking "Any" (a null [option]) differs from
/// closing the sheet, which returns null.
class ProductFilterChoice {
  const ProductFilterChoice(this.option);
  final ProductFilterOption? option;
}

Future<ProductFilterChoice?> showProductFilterOptions(
  BuildContext context, {
  required String companyId,
  required ProductFilterField field,
  ProductFilterOption? selected,
  bool allowAny = true,
}) {
  return showModalBottomSheet<ProductFilterChoice>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) =>
        _ProductFilterOptionSheet(companyId: companyId, field: field, selected: selected, allowAny: allowAny),
  );
}

class _ProductFilterOptionSheet extends ConsumerStatefulWidget {
  const _ProductFilterOptionSheet({
    required this.companyId,
    required this.field,
    this.selected,
    required this.allowAny,
  });

  final String companyId;
  final ProductFilterField field;
  final ProductFilterOption? selected;
  final bool allowAny;

  @override
  ConsumerState<_ProductFilterOptionSheet> createState() => _ProductFilterOptionSheetState();
}

class _ProductFilterOptionSheetState extends ConsumerState<_ProductFilterOptionSheet> {
  Timer? _debounce;
  String _text = '';

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => setState(() => _text = value.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final args = (companyId: widget.companyId, field: widget.field, text: _text);
    final options = ref.watch(productFilterOptionsProvider(args));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(child: Text(widget.field.label, style: Theme.of(context).textTheme.titleLarge)),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: AppSearchField(hint: 'Search ${widget.field.label.toLowerCase()}', onChanged: _onChanged),
            ),
            Expanded(
              child: options.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => AppErrorView(
                  message: error is ApiException ? error.message : 'Unable to load the list. Please try again.',
                  onRetry: () => ref.invalidate(productFilterOptionsProvider(args)),
                ),
                data: _buildList,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList(List<ProductFilterOption> options) {
    if (options.isEmpty && _text.isNotEmpty) {
      return const EmptyResultsView(icon: Icons.search_off_rounded, message: 'Nothing matches that search.');
    }
    final t = context.tokens;
    final truncated = options.length >= ProductFilterRemoteDatasource.optionLimit;
    return ListView(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
      children: [
        if (widget.allowAny && _text.isEmpty) _tile(null),
        for (final option in options) _tile(option),
        if (truncated)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Showing the first ${options.length}. Type to find others.',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.muted, fontSize: 13),
            ),
          ),
      ],
    );
  }

  Widget _tile(ProductFilterOption? option) {
    final t = context.tokens;
    final selected = option == widget.selected;
    return ListTile(
      selected: selected,
      selectedColor: t.primary,
      title: Text(option?.label ?? 'Any', style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: option == null || option.description.isEmpty ? null : Text(option.code),
      trailing: selected ? Icon(Icons.check_rounded, color: t.primary) : null,
      onTap: () => Navigator.of(context).pop(ProductFilterChoice(option)),
    );
  }
}
