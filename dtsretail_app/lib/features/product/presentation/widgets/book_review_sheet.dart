import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../purchase_receive/data/receive_repository.dart';
import '../../domain/book_changes.dart';
import '../../domain/entities/product.dart';
import '../providers/product_providers.dart';
import 'book_lookup_dialog.dart';

/// Shows what the found book would change on [product], and saves what the
/// user leaves ticked.
Future<void> showBookReview(BuildContext context, {required Product product, required BookMatch match}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 600),
      builder: (_) => _BookReviewSheet(product: product, match: match),
    );

class _BookReviewSheet extends ConsumerStatefulWidget {
  const _BookReviewSheet({required this.product, required this.match});

  final Product product;
  final BookMatch match;

  @override
  ConsumerState<_BookReviewSheet> createState() => _BookReviewSheetState();
}

class _BookReviewSheetState extends ConsumerState<_BookReviewSheet> {
  Product get _product => widget.product;

  late final _changes = bookChanges(
    _product,
    widget.match.book,
    publisher: widget.match.publisher,
    language: widget.match.language,
  );
  late final _ticked = {
    for (final change in _changes)
      if (change.suggested) change,
  };

  String get _coverUrl => widget.match.book.imageUrl;

  /// A picture that is already there is replaced only when asked.
  late bool _useCover = _coverUrl.isNotEmpty && (_product.imageUrl ?? '').isEmpty;

  /// Kept so that saving again after a failure does not upload twice.
  String? _uploadedUrl;
  bool _saving = false;
  String? _error;

  int get _count => _ticked.length + (_useCover ? 1 : 0);

  Future<void> _save() async {
    final auth = ref.read(authStateProvider);
    if (auth is! AuthAuthenticated) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final fields = <String, dynamic>{
        for (final change in _changes)
          if (_ticked.contains(change)) ...change.fields,
        'lookupSource': widget.match.book.source,
      };
      if (_useCover) {
        fields['prodImage'] = _uploadedUrl ??= await ref
            .read(receiveRepositoryProvider)
            .uploadProductImageFrom(_product.companyId, _product.productTypeCode, _product.productCode, _coverUrl);
      }
      await ref.read(productUpdaterProvider)(
        companyId: _product.companyId,
        productTypeCode: _product.productTypeCode,
        productCode: _product.productCode,
        changes: fields,
        userId: auth.session.loginId,
      );
      ref.invalidate(productDetailProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Product saved')));
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save: ${error is ApiException ? error.message : error}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final book = widget.match.book;
    final nothing = _changes.isEmpty && _coverUrl.isEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Use these details?', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text('Found on ${book.sourceName}', style: TextStyle(color: t.muted, fontSize: 13)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close_rounded),
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            children: [
              if (nothing)
                const BannerCard(
                  tone: AppTone.success,
                  icon: Icons.check_circle_rounded,
                  title: 'Your product already has all of this.',
                ),
              if (_coverUrl.isNotEmpty) _cover(t),
              for (final change in _changes) _change(change, t),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  BannerCard(tone: AppTone.danger, icon: Icons.error_outline_rounded, title: _error!),
                  const SizedBox(height: 10),
                ],
                if (_saving) ...[const LinearProgressIndicator(), const SizedBox(height: 10)],
                if (!nothing)
                  FilledButton(
                    onPressed: _saving || _count == 0 ? null : _save,
                    child: Text(_saving ? 'Saving…' : 'Save $_count ${_count == 1 ? 'detail' : 'details'}'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _cover(AppTokens t) {
    final current = _product.imageUrl ?? '';
    return CheckboxListTile(
      key: const Key('use_cover'),
      dense: true,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      value: _useCover,
      onChanged: _saving ? null : (value) => setState(() => _useCover = value!),
      title: Text(
        'Picture',
        style: TextStyle(color: t.muted, fontSize: 12, fontWeight: FontWeight.w600),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          children: [
            if (current.isNotEmpty) ...[
              BookCover(url: current, width: 48, height: 66),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.arrow_forward_rounded, size: 18, color: t.muted),
              ),
            ],
            BookCover(url: _coverUrl, width: 48, height: 66),
          ],
        ),
      ),
    );
  }

  Widget _change(BookChange change, AppTokens t) => CheckboxListTile(
    key: Key('use_${change.label}'),
    dense: true,
    controlAffinity: ListTileControlAffinity.leading,
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    value: _ticked.contains(change),
    onChanged: _saving ? null : (value) => setState(() => value! ? _ticked.add(change) : _ticked.remove(change)),
    title: Text(
      change.label,
      style: TextStyle(color: t.muted, fontSize: 12, fontWeight: FontWeight.w600),
    ),
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          change.found,
          style: TextStyle(color: t.text, fontSize: 14, fontWeight: FontWeight.w600),
        ),
        if (change.current.isNotEmpty)
          Text('Now: ${change.current}', style: TextStyle(color: t.muted, fontSize: 12, height: 1.4)),
      ],
    ),
  );
}
