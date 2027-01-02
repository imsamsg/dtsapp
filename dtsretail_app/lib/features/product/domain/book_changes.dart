import 'package:intl/intl.dart';
import '../../purchase_receive/data/book_lookup.dart';
import 'entities/product.dart';

/// One detail of a product that a found book can fill in.
class BookChange {
  const BookChange({
    required this.label,
    required this.current,
    required this.found,
    required this.fields,
    this.suggested = true,
  });

  final String label;

  /// What the product has now, empty when nothing.
  final String current;
  final String found;

  /// Server field name -> value to save.
  final Map<String, dynamic> fields;

  /// Ticked to start with.
  final bool suggested;
}

/// The best text to look [product] up by: its ISBN, or else its title.
String bookQuery(Product product) {
  // The shop's own 10-digit codes can look like an ISBN-10. Those are used as
  // the product code too.
  final ownCode = product.productBarcode == product.productCode && product.productBarcode.length == 10;
  for (final code in [product.isbn13, if (!ownCode) product.productBarcode]) {
    final isbn = isbnOf(code);
    if (isbn != null && _isBookNumber(isbn)) return isbn;
  }
  return product.productTitle;
}

/// Checks the last digit, and that a 13-digit number is one for books.
bool _isBookNumber(String isbn) {
  final digits = [for (final c in isbn.split('')) c == 'X' ? 10 : int.parse(c)];
  if (digits.length == 10) {
    return digits.indexed.fold(0, (sum, d) => sum + d.$2 * (10 - d.$1)) % 11 == 0;
  }
  if (!isbn.startsWith('978') && !isbn.startsWith('979')) return false;
  return digits.indexed.fold(0, (sum, d) => sum + d.$2 * (d.$1.isOdd ? 3 : 1)) % 10 == 0;
}

/// What differs between [product] and [book]. Selling price and cost are never
/// touched. [publisher] and [language] are the codes on the server's lists; a
/// language that is not on the list is left out.
List<BookChange> bookChanges(
  Product product,
  BookInfo book, {
  required String publisher,
  required ({String code, String name})? language,
}) {
  final changes = <BookChange>[];
  void add(String label, String current, String found, Map<String, dynamic> fields, {bool suggested = true}) {
    if (found.isEmpty || _same(current, found)) return;
    changes.add(BookChange(label: label, current: current, found: found, fields: fields, suggested: suggested));
  }

  add('Title', product.productTitle, book.title, {
    'productTitle': book.title,
    // Titles here often carry the edition or print, which the sources leave out.
  }, suggested: product.productTitle.isEmpty);
  final authors = book.authors.join(', ');
  add('Authors', product.author, authors, {'productAuthor': authors});
  if (publisher != product.productBrand) {
    add('Publisher', product.productBrand, book.publisher, {'productBrand': publisher});
  }
  // A month or a year alone cannot replace a full date on the server.
  if (_published(book.publishedDate) case (final text, final fields)
      when (product.publishedOn == null || fields.containsKey('productPubDate')) &&
          !product.publicationDate.endsWith(text)) {
    add('Published', product.publicationDate, text, fields);
  }
  add('ISBN-13', product.isbn13, book.isbn13, {
    'productIsbn13': book.isbn13,
    if (book.isbn10.isNotEmpty) 'productIsbn10': book.isbn10,
  });
  if (product.productBarcode.isEmpty) add('Barcode', '', book.isbn13, {'productBarcode': book.isbn13});
  if (language != null && language.code != product.languageCode) {
    add('Language', product.languageCode, language.name, {'languageCode': language.code});
  }
  if (book.pageCount > 0) {
    add('Pages', product.pages > 0 ? '${product.pages}' : '', '${book.pageCount}', {'pages': book.pageCount});
  }
  if (book.listPrice case final price? when price > 0 && book.currency.isNotEmpty) {
    String money(String currency, double value) => '$currency ${value.toStringAsFixed(2)}'.trim();
    add(
      'Publication price',
      product.publicationPrice > 0 ? money(product.publicationCurrency, product.publicationPrice) : '',
      money(book.currency, price),
      {'productOriginPrice': price, 'productOriginCurr': book.currency},
    );
  }
  return changes;
}

bool _same(String a, String b) => _plain(a) == _plain(b);

String _plain(String text) => text.toLowerCase().replaceAll(RegExp(r'[\s.,:;-]+'), ' ').trim();

/// Sources give a full date, a month or only a year.
(String, Map<String, dynamic>)? _published(String text) {
  final match = RegExp(r'^(\d{4})(?:-(\d{1,2})(?:-(\d{1,2}))?)?').firstMatch(text.trim());
  if (match == null) return null;
  final year = int.parse(match[1]!);
  final month = int.tryParse(match[2] ?? '');
  final day = int.tryParse(match[3] ?? '');
  if (month == null || month < 1 || month > 12) return ('$year', {'publishYear': year});
  final date = DateTime(year, month, day ?? 1);
  if (day == null || date.month != month) {
    return (DateFormat('MMM yyyy').format(DateTime(year, month)), {'publishMonth': month, 'publishYear': year});
  }
  return (
    DateFormat('d MMM yyyy').format(date),
    {'productPubDate': DateFormat('yyyy-MM-dd').format(date), 'publishMonth': month, 'publishYear': year},
  );
}

/// Names for the language codes the sources use, as the server's list has names.
String languageName(String language) =>
    const {
      'en': 'English',
      'eng': 'English',
      'en_us': 'English',
      'en-us': 'English',
      'en-gb': 'English',
      'zh': 'Chinese',
      'zh-cn': 'Chinese',
      'zh-tw': 'Chinese',
      'chi': 'Chinese',
      'zho': 'Chinese',
      'ms': 'Malay',
      'may': 'Malay',
      'msa': 'Malay',
      'ta': 'Tamil',
      'tam': 'Tamil',
      'id': 'Indonesian',
      'ind': 'Indonesian',
      'ar': 'Arabic',
      'ara': 'Arabic',
      'hi': 'Hindi',
      'hin': 'Hindi',
      'ja': 'Japanese',
      'jpn': 'Japanese',
      'ko': 'Korean',
      'kor': 'Korean',
      'fr': 'French',
      'fre': 'French',
      'fra': 'French',
      'de': 'German',
      'ger': 'German',
      'deu': 'German',
      'es': 'Spanish',
      'spa': 'Spanish',
    }[language.trim().toLowerCase()] ??
    language.trim();
