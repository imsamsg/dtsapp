import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_call_guard.dart';
import '../../../core/api/dio_client.dart';

/// A book as a lookup source describes it.
class BookInfo {
  const BookInfo({
    required this.source,
    required this.title,
    this.authors = const [],
    this.publisher = '',
    this.publishedDate = '',
    this.isbn13 = '',
    this.isbn10 = '',
    this.pageCount = 0,
    this.imageUrl = '',
    this.listPrice,
    this.currency = '',
    this.description = '',
    this.language = '',
  });

  /// [source] is the one that was asked.
  BookInfo.fromServer(Map<String, dynamic> json, {String? source})
    : source = source ?? (json['source'] as String?) ?? '',
      title = (json['title'] as String?) ?? '',
      authors = [for (final a in (json['authors'] as List?) ?? const []) '$a'],
      publisher = (json['publisher'] as String?) ?? '',
      publishedDate = (json['publishedDate'] as String?) ?? '',
      isbn13 = (json['isbn13'] as String?) ?? '',
      isbn10 = (json['isbn10'] as String?) ?? '',
      pageCount = ((json['pageCount'] as num?) ?? 0).toInt(),
      imageUrl = (json['imageUrl'] as String?) ?? '',
      listPrice = (json['publisherPrice'] as num?)?.toDouble(),
      currency = (json['currency'] as String?) ?? '',
      description = (json['description'] as String?) ?? '',
      language = (json['language'] as String?) ?? '';

  /// GOOGLE, ISBNDB or OPENLIB.
  final String source;
  final String title;
  final List<String> authors;
  final String publisher;
  final String publishedDate;
  final String isbn13;
  final String isbn10;
  final int pageCount;
  final String imageUrl;
  final double? listPrice;
  final String currency;
  final String description;

  /// A code such as en, or a name.
  final String language;

  String get sourceName => bookSourceNames[source] ?? source;

  /// The ISBNs it carries, without blanks.
  Set<String> get isbns => {isbn13, isbn10}..remove('');

  /// This book with what it lacks taken from [other], the same book from
  /// another source. What this book has is kept.
  BookInfo fillFrom(BookInfo other) => BookInfo(
    source: source,
    title: title.isNotEmpty ? title : other.title,
    authors: authors.isNotEmpty ? authors : other.authors,
    publisher: publisher.isNotEmpty ? publisher : other.publisher,
    publishedDate: publishedDate.isNotEmpty ? publishedDate : other.publishedDate,
    isbn13: isbn13.isNotEmpty ? isbn13 : other.isbn13,
    isbn10: isbn10.isNotEmpty ? isbn10 : other.isbn10,
    pageCount: pageCount > 0 ? pageCount : other.pageCount,
    imageUrl: imageUrl.isNotEmpty ? imageUrl : other.imageUrl,
    listPrice: listPrice ?? other.listPrice,
    currency: listPrice != null ? currency : other.currency,
    description: description.isNotEmpty ? description : other.description,
    language: language.isNotEmpty ? language : other.language,
  );
}

/// Google Books often has a book without its cover. Then the other
/// switched-on sources, ISBNdb first, are asked for the same ISBN, and the
/// cover and any other missing details come from the first that has a cover.
/// A result with another ISBN is never used.
Future<BookInfo> completeBook(
  BookInfo book,
  List<String> sources,
  Future<List<BookInfo>> Function(String source, String isbn) search,
) async {
  final isbns = book.isbns;
  if (book.imageUrl.isNotEmpty || isbns.isEmpty) return book;
  final isbn = book.isbn13.isNotEmpty ? book.isbn13 : book.isbn10;
  final others = [
    if (sources.contains('ISBNDB')) 'ISBNDB',
    ...sources.where((s) => s != 'ISBNDB'),
  ].where((s) => s != book.source);
  var result = book;
  for (final source in others) {
    try {
      final same = (await search(source, isbn)).where((other) => other.isbns.any(isbns.contains)).firstOrNull;
      if (same != null) result = result.fillFrom(same);
    } catch (_) {
      // The book is still usable without a cover.
    }
    if (result.imageUrl.isNotEmpty) break;
  }
  return result;
}

const bookSourceNames = {'GOOGLE': 'Google Books', 'ISBNDB': 'ISBNdb', 'OPENLIB': 'Open Library'};

/// Which sources to ask, and why ISBNdb is not asked (null when it is).
typedef BookSources = ({List<String> order, String? isbndbOff});

/// The outcome of asking the sources in order: the first match, which sources
/// had nothing, and which could not be asked.
typedef BookLookupResult = ({BookInfo? book, List<String> asked, List<String> failed});

/// Text that is an ISBN or EAN, without hyphens; null otherwise.
String? isbnOf(String text) {
  final digits = text.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
  return RegExp(r'^(\d{13}|\d{9}[\dX])$').hasMatch(digits) ? digits : null;
}

/// The book lookup of the web app's product screen (Settings › Book Lookup):
/// the switched-on sources in their order, the next one only when the one
/// before has no match or cannot be reached. Google Books is asked from the
/// phone; ISBNdb (its key stays on the server) and Open Library through the
/// server.
class BookLookup {
  BookLookup(this._api, this._google);

  final Dio _api;
  final Dio _google;

  static const googleUrl = 'https://www.googleapis.com/books/v1/volumes';

  /// Switched-on sources, first asked first.
  Future<List<String>> order(String companyId) async => (await sources(companyId)).order;

  /// The sources to ask, first asked first, and why ISBNdb is left out when
  /// it is. ISBNdb is only asked when it is switched on and has a key. When
  /// the settings cannot be read, Google Books and ISBNdb are both tried, so
  /// the server can say why ISBNdb cannot answer.
  Future<BookSources> sources(String companyId) async {
    final Map<String, dynamic> data;
    try {
      final response = await _api.get('/book-lookup/settings', queryParameters: {'companyId': companyId});
      data = response.data as Map<String, dynamic>;
    } catch (_) {
      return (order: const ['GOOGLE', 'ISBNDB'], isbndbOff: null);
    }
    final order = [for (final s in (data['order'] as List?) ?? const []) '$s'];
    final problem = '${data['isbndbKeyProblem'] ?? ''}'.trim();
    final String? off = switch ((data['isbndbEnabled'], data['isbndbKeySet'])) {
      (true, false) => problem.isNotEmpty ? problem : 'No API key. Add one in Settings › Book Lookup.',
      (true, _) => null,
      _ => 'Switched off. Turn it on in Settings › Book Lookup.',
    };
    return (order: [for (final s in order) if (s != 'ISBNDB' || off == null) s], isbndbOff: off);
  }

  /// Looks [query] (an ISBN, barcode or title) up in each source in order.
  Future<BookLookupResult> lookup(String companyId, String query) async {
    final asked = <String>[];
    final failed = <String>[];
    final sources = await order(companyId);
    for (final source in sources) {
      try {
        final found = await search(companyId, source, query);
        if (found != null) {
          return (book: await complete(companyId, found, sources), asked: asked, failed: failed);
        }
        asked.add(source);
      } catch (_) {
        failed.add(source);
      }
    }
    return (book: null, asked: asked, failed: failed);
  }

  /// [book] with its cover and other missing details from the other sources.
  Future<BookInfo> complete(String companyId, BookInfo book, List<String> sources) =>
      completeBook(book, sources, (source, isbn) => searchAll(companyId, source, isbn, max: 3));

  Future<BookInfo?> search(String companyId, String source, String query) async =>
      (await searchAll(companyId, source, query, max: 1)).firstOrNull;

  /// Every match [source] has for [query], best first.
  Future<List<BookInfo>> searchAll(String companyId, String source, String query, {int max = 10}) async {
    final isbn = isbnOf(query);
    if (source == 'GOOGLE') {
      final response = await _google.get(
        googleUrl,
        queryParameters: {'q': isbn == null ? query : 'isbn:$isbn', 'maxResults': max},
      );
      final items = ((response.data as Map<String, dynamic>)['items'] as List?) ?? const [];
      return [for (final item in items) googleBook(item as Map<String, dynamic>)];
    }
    final path = switch (source) {
      'ISBNDB' => '/book-lookup/isbndb',
      'OPENLIB' => '/book-lookup/openlibrary',
      _ => null,
    };
    if (path == null) return const [];
    return guardApiCall(() async {
      final response = await _api.get(path, queryParameters: {'companyId': companyId, 'q': isbn ?? query, 'max': max});
      return [
        for (final book in (response.data as List?) ?? const [])
          BookInfo.fromServer(book as Map<String, dynamic>, source: source),
      ];
    });
  }

  /// Same reading of a Google Books volume as the web app.
  static BookInfo googleBook(Map<String, dynamic> item) {
    final info = (item['volumeInfo'] as Map<String, dynamic>?) ?? const {};
    final sale = (item['saleInfo'] as Map<String, dynamic>?) ?? const {};
    final ids = [for (final id in (info['industryIdentifiers'] as List?) ?? const []) id as Map<String, dynamic>];
    String id(String type) => (ids.where((i) => i['type'] == type).firstOrNull?['identifier'] as String?) ?? '';
    final images = (info['imageLinks'] as Map<String, dynamic>?) ?? const {};
    final list = (sale['listPrice'] as Map<String, dynamic>?) ?? const {};
    return BookInfo(
      source: 'GOOGLE',
      title: (info['title'] as String?) ?? '',
      authors: [for (final a in (info['authors'] as List?) ?? const []) '$a'],
      publisher: (info['publisher'] as String?) ?? '',
      publishedDate: (info['publishedDate'] as String?) ?? '',
      isbn13: id('ISBN_13'),
      isbn10: id('ISBN_10'),
      pageCount: ((info['pageCount'] as num?) ?? 0).toInt(),
      imageUrl: ((images['thumbnail'] ?? images['smallThumbnail'] ?? '') as String)
          .replaceAll('&edge=curl', '')
          .replaceFirst(RegExp(r'^http://'), 'https://'),
      listPrice: (list['amount'] as num?)?.toDouble(),
      currency: (list['currencyCode'] as String?) ?? '',
      description: (info['description'] as String?) ?? '',
      language: (info['language'] as String?) ?? '',
    );
  }
}

final bookLookupProvider = Provider(
  (ref) => BookLookup(
    ref.watch(dioClientProvider),
    Dio(BaseOptions(connectTimeout: const Duration(seconds: 8), receiveTimeout: const Duration(seconds: 12))),
  ),
);
