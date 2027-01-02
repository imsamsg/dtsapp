import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../purchase_receive/data/book_lookup.dart';
import '../../domain/book_changes.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/product_filter.dart';
import '../providers/product_filter_providers.dart';

/// The chosen book, with its publisher and language as the server knows them.
typedef BookMatch = ({BookInfo book, String publisher, ({String code, String name})? language});

/// Asks the sources about [product], showing how far it is, and lets the user
/// choose when there are several matches. Null when closed without a book.
Future<BookMatch?> showBookLookup(BuildContext context, Product product) => showDialog<BookMatch>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _BookLookupDialog(product: product),
);

enum _Step { asking, found, none, failed, off }

class _BookLookupDialog extends ConsumerStatefulWidget {
  const _BookLookupDialog({required this.product});

  final Product product;

  @override
  ConsumerState<_BookLookupDialog> createState() => _BookLookupDialogState();
}

class _BookLookupDialogState extends ConsumerState<_BookLookupDialog> {
  late String _query = bookQuery(widget.product);
  Map<String, _Step> _steps = {};
  List<BookInfo> _books = const [];
  bool _busy = true;

  /// Why a source could not answer or was not asked.
  Map<String, String> _notes = {};

  /// The sources each listed book was found in.
  Map<BookInfo, List<String>> _from = {};

  /// The switched-on sources, in the order they are asked.
  List<String> _sources = const [];

  /// Shown while another source is asked for the cover.
  String? _coverFrom;

  /// For another try, with a shorter title or an ISBN.
  late final _text = TextEditingController(text: widget.product.productTitle);

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _searchAgain() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _query = isbnOf(text) ?? text;
    _search();
  }

  Future<void> _search() async {
    final companyId = widget.product.companyId;
    final lookup = ref.read(bookLookupProvider);
    setState(() {
      _busy = true;
      _steps = {};
      _notes = {};
      _books = const [];
    });
    final (:order, :isbndbOff) = await lookup.sources(companyId);
    if (!mounted) return;
    // Google Books and ISBNdb first, then any other source the company uses.
    // ISBNdb is always listed, so the user sees why it was not asked.
    final sources = [
      if (order.contains('GOOGLE')) 'GOOGLE',
      if (order.contains('ISBNDB')) 'ISBNDB',
      ...order.where((source) => source != 'GOOGLE' && source != 'ISBNDB'),
    ];
    _sources = sources;
    setState(() {
      _steps = {
        for (final source in sources) source: _Step.asking,
        if (isbndbOff != null) 'ISBNDB': _Step.off,
      };
      if (isbndbOff != null) _notes['ISBNDB'] = isbndbOff;
    });
    // Every source at once, so ISBNdb answers even when Google Books has the book.
    final answers = await Future.wait([
      for (final source in sources)
        lookup
            .searchAll(companyId, source, _query)
            .then<List<BookInfo>?>((books) => books.where((book) => book.title.isNotEmpty).toList())
            .catchError((Object error) {
              _notes[source] = _reason(error);
              return null;
            }),
    ]);
    if (!mounted) return;
    final merged = <({BookInfo book, List<String> from})>[];
    for (final (index, source) in sources.indexed) {
      final books = answers[index];
      _steps[source] = switch (books) {
        null => _Step.failed,
        [] => _Step.none,
        _ => _Step.found,
      };
      for (final book in books ?? const <BookInfo>[]) {
        // The same ISBN from another source is one choice, with what it lacks filled in.
        final at = merged.indexWhere((m) => !m.from.contains(source) && m.book.isbns.any(book.isbns.contains));
        if (at < 0) {
          merged.add((book: book, from: [source]));
        } else {
          merged[at] = (book: merged[at].book.fillFrom(book), from: [...merged[at].from, source]);
        }
      }
    }
    _from = {for (final m in merged) m.book: m.from};
    if (merged.length == 1) return _choose(merged.single.book);
    // Nothing was reached, so the same search is worth another try.
    if (merged.isEmpty && _steps.values.every((step) => step == _Step.failed || step == _Step.off)) {
      _text.text = _query;
    }
    setState(() {
      _busy = false;
      _books = [for (final m in merged) m.book];
    });
  }

  /// What the server said, without the exception type in front.
  static String _reason(Object error) {
    final text = '$error'.replaceFirst(RegExp(r'^\w*Exception:\s*'), '').trim();
    return text.isEmpty ? 'Could not be reached.' : text;
  }

  Future<void> _choose(BookInfo book) async {
    setState(() {
      _busy = true;
      _books = const [];
      if (book.imageUrl.isEmpty && book.isbns.isNotEmpty && _sources.any((s) => s != book.source)) {
        _coverFrom = [for (final s in _sources.where((s) => s != book.source)) bookSourceNames[s] ?? s].join(' or ');
      }
    });
    final lookup = ref.read(bookLookupProvider);
    book = await completeBook(
      book,
      _sources,
      (source, isbn) => lookup.searchAll(widget.product.companyId, source, isbn, max: 3),
    );
    if (!mounted) return;
    setState(() => _coverFrom = null);
    final publisher = await _option(ProductFilterField.publisher, book.publisher);
    final language = await _option(ProductFilterField.language, languageName(book.language));
    if (!mounted) return;
    Navigator.of(context).pop((
      book: book,
      // The server also takes a publisher that is not on its list.
      publisher: publisher?.code ?? book.publisher,
      language: language == null ? null : (code: language.code, name: language.label),
    ));
  }

  /// The entry on the server's list with exactly this name or code.
  Future<ProductFilterOption?> _option(ProductFilterField field, String text) async {
    if (text.isEmpty) return null;
    try {
      final options = await ref
          .read(productFilterDatasourceProvider)
          .options(companyId: widget.product.companyId, field: field, text: text);
      final name = text.toLowerCase();
      return options
          .where((option) => option.description.toLowerCase() == name || option.code.toLowerCase() == name)
          .firstOrNull;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final byTitle = isbnOf(_query) == null;
    final (title, message) = switch ((_busy, _books.isEmpty)) {
      (true, _) when _coverFrom != null => ('Getting the cover', 'This book has no picture there. Asking $_coverFrom.'),
      (true, _) => ('Looking up this book', byTitle ? 'By title: $_query' : 'ISBN $_query'),
      (_, false) => ('${_books.length} books found', 'Choose the one that matches your product.'),
      _ when _steps.isEmpty => ('Book lookup is off', 'No source is switched on for this company.'),
      _ when _steps.values.every((step) => step == _Step.failed || step == _Step.off) => (
        'Could not look up this book',
        'The sources could not be reached. Check the connection and try again.',
      ),
      _ => ('No book found', byTitle ? 'Nothing matches "$_query".' : 'Nothing matches ISBN $_query.'),
    };
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                message,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.muted, fontSize: 13.5, height: 1.4),
              ),
              const SizedBox(height: 14),
              if (_busy) ...[const LinearProgressIndicator(), const SizedBox(height: 12)],
              if (_books.isEmpty)
                for (final MapEntry(key: source, value: step) in _steps.entries)
                  _SourceStep(source: source, step: step, note: _notes[source])
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _books.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) => _BookTile(
                      book: _books[index],
                      from: _from[_books[index]] ?? [_books[index].source],
                      onTap: () => _choose(_books[index]),
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              if (!_busy && _steps.isNotEmpty) ...[
                TextField(
                  key: const Key('book_query'),
                  controller: _text,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _searchAgain(),
                  decoration: InputDecoration(
                    labelText: 'Search by title or ISBN',
                    suffixIcon: IconButton(
                      tooltip: 'Search again',
                      icon: const Icon(Icons.search_rounded),
                      onPressed: _searchAgain,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(_busy || _books.isNotEmpty ? 'Cancel' : 'Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceStep extends StatelessWidget {
  const _SourceStep({required this.source, required this.step, this.note});

  final String source;
  final _Step step;

  /// Why it could not answer or was not asked.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (icon, color, text) = switch (step) {
      _Step.asking => (Icons.sync_rounded, t.primary, 'Searching…'),
      _Step.found => (Icons.check_circle_rounded, t.successFg, 'Found'),
      _Step.none => (Icons.remove_circle_outline_rounded, t.muted, 'Not found'),
      _Step.failed => (Icons.error_outline_rounded, t.dangerFg, 'Not available'),
      _Step.off => (Icons.block_rounded, t.muted, 'Not asked'),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(bookSourceNames[source] ?? source, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (note != null && step != _Step.found && step != _Step.none)
                  Text(note!, style: TextStyle(color: t.muted, fontSize: 12, height: 1.35)),
              ],
            ),
          ),
          Text(text, style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _BookTile extends StatelessWidget {
  const _BookTile({required this.book, required this.from, required this.onTap});

  final BookInfo book;

  /// The sources that have this book.
  final List<String> from;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final about = [
      if (book.publisher.isNotEmpty) book.publisher,
      if (book.publishedDate.length >= 4) book.publishedDate.substring(0, 4),
      if (book.pageCount > 0) '${book.pageCount} pages',
    ].join(' · ');
    final isbn = book.isbn13.isNotEmpty ? book.isbn13 : book.isbn10;
    Widget line(String text) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: t.muted, fontSize: 12, height: 1.4),
    );
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          BookCover(url: book.imageUrl, width: 48, height: 66),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w700),
                ),
                if (book.authors.isNotEmpty) line(book.authors.join(', ')),
                if (about.isNotEmpty) line(about),
                if (isbn.isNotEmpty) line('ISBN $isbn'),
                line(from.map((s) => bookSourceNames[s] ?? s).join(' + ')),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: t.muted),
        ],
      ),
    );
  }
}

/// A small cover from a lookup source or the catalogue.
class BookCover extends StatelessWidget {
  const BookCover({super.key, required this.url, required this.width, required this.height});

  final String url;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final none = Icon(Icons.menu_book_rounded, color: t.muted, size: width * .45);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.small),
      child: Container(
        width: width,
        height: height,
        color: t.bg,
        alignment: Alignment.center,
        child: url.isEmpty
            ? none
            : Image.network(url, width: width, height: height, fit: BoxFit.cover, errorBuilder: (_, _, _) => none),
      ),
    );
  }
}
