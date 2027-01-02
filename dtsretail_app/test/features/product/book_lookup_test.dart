import 'package:dtsretail_app/features/authentication/domain/entities/auth_session.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/features/product/data/datasource/remote/product_filter_remote_datasource.dart';
import 'package:dtsretail_app/features/product/domain/book_changes.dart';
import 'package:dtsretail_app/features/product/domain/entities/product.dart';
import 'package:dtsretail_app/features/product/domain/entities/product_filter.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_filter_providers.dart';
import 'package:dtsretail_app/features/product/presentation/providers/product_providers.dart';
import 'package:dtsretail_app/features/product/presentation/widgets/book_lookup_button.dart';
import 'package:dtsretail_app/features/purchase_receive/data/book_lookup.dart';
import 'package:dtsretail_app/features/purchase_receive/data/receive_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Product _product({
  String code = '2007786553',
  String barcode = '9780306406157',
  String title = 'GARDEN PLANTS 2ND EDITION',
  String author = '',
  String brand = '',
  String published = '',
  DateTime? publishedOn,
}) => Product(
  companyId: 'BAS',
  productTypeCode: 'BOOK',
  productCode: code,
  productBarcode: barcode,
  productTitle: title,
  productBrand: brand,
  isEnabled: true,
  isDiscontinued: false,
  priceWithGst: 29.9,
  priceWithoutGst: 27.43,
  cost: 13,
  uom: 'CPY',
  qtyOnHand: 1,
  author: author,
  publicationDate: published,
  publishedOn: publishedOn,
);

BookInfo _book(
  String title, {
  String source = 'GOOGLE',
  String image = '',
  String date = '2014-05',
  String isbn13 = '9780306406157',
}) => BookInfo(
  source: source,
  title: title,
  authors: const ['A. Tan', 'B. Lee'],
  publisher: 'Nature Press',
  publishedDate: date,
  isbn13: isbn13,
  isbn10: isbn13 == '9780306406157' ? '0306406152' : '',
  pageCount: 840,
  language: 'en',
  imageUrl: image,
);

class _Lookup extends Fake implements BookLookup {
  _Lookup(this.answers, {this.switchedOn = const ['ISBNDB', 'GOOGLE'], this.isbndbOff});

  /// Source -> books, or null when it cannot be reached.
  final Map<String, List<BookInfo>?> answers;
  final List<String> switchedOn;
  final asked = <(String, String)>[];

  final String? isbndbOff;

  @override
  Future<List<String>> order(String companyId) async => switchedOn;

  @override
  Future<BookSources> sources(String companyId) async => (order: switchedOn, isbndbOff: isbndbOff);

  @override
  Future<List<BookInfo>> searchAll(String companyId, String source, String query, {int max = 10}) async {
    asked.add((source, query));
    return answers[source] ?? (throw Exception('offline'));
  }
}

class _Options extends Fake implements ProductFilterRemoteDatasource {
  @override
  Future<List<ProductFilterOption>> options({
    required String companyId,
    required ProductFilterField field,
    String text = '',
  }) async => switch (field) {
    ProductFilterField.publisher => const [ProductFilterOption(code: 'NATP', description: 'NATURE PRESS')],
    _ => const [ProductFilterOption(code: 'ENG', description: 'English')],
  };
}

class _Receive extends Fake implements ReceiveRepository {
  final uploads = <String>[];

  @override
  Future<String> uploadProductImageFrom(String companyId, String type, String code, String imageUrl) async {
    uploads.add(imageUrl);
    return 'https://files/cover.jpg';
  }
}

class _Auth extends StateNotifier<AuthState> implements AuthStateNotifier {
  _Auth()
    : super(
        AuthAuthenticated(
          AuthSession(
            loginId: 'SAM',
            firstName: 'Sam',
            lastName: 'Tan',
            fullName: 'Sam Tan',
            companyId: 'BAS',
            branchId: 'BAS1',
            roleName: 'STAFF',
            features: const [],
            accessToken: 'a',
            refreshToken: 'r',
            accessTokenExpiresAt: DateTime(2100),
          ),
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late List<Map<String, dynamic>> saved;
  late _Receive receive;

  Future<void> open(WidgetTester tester, _Lookup lookup, {Product? product}) async {
    tester.view
      ..physicalSize = const Size(400, 860)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    saved = [];
    receive = _Receive();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => _Auth()),
          bookLookupProvider.overrideWithValue(lookup),
          productFilterDatasourceProvider.overrideWithValue(_Options()),
          receiveRepositoryProvider.overrideWithValue(receive),
          productUpdaterProvider.overrideWithValue(({
            required companyId,
            required productTypeCode,
            required productCode,
            required changes,
            required userId,
          }) async {
            saved.add(changes);
          }),
        ],
        child: MaterialApp(
          home: Scaffold(body: BookLookupButton(product: product ?? _product())),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('book_lookup')));
    await tester.pumpAndSettle();
  }

  test('looks up by a real ISBN, and by title for the shop\'s own codes', () {
    expect(bookQuery(_product()), '9780306406157');
    expect(bookQuery(_product(barcode: '0-306-40615-2')), '0306406152');
    // Own code, other barcode, wrong check digit.
    for (final barcode in ['2007786553', '8888021200096', '9780306406158', '']) {
      expect(bookQuery(_product(barcode: barcode)), 'GARDEN PLANTS 2ND EDITION');
    }
    expect(bookQuery(_product(code: '0306406152', barcode: '0306406152')), 'GARDEN PLANTS 2ND EDITION');
  });

  test('a year alone does not replace a full date', () {
    List<String> labels(Product product, String date) => [
      for (final change in bookChanges(product, _book('T', date: date), publisher: 'X', language: null)) change.label,
    ];
    final full = _product(published: '3 May 2014', publishedOn: DateTime(2014, 5, 3));
    expect(labels(full, '2013'), isNot(contains('Published')));
    expect(labels(full, '2013-02-01'), contains('Published'));
    expect(labels(_product(published: 'May 2014'), '2014'), isNot(contains('Published')));
    expect(labels(_product(), '2014'), contains('Published'));
  });

  testWidgets('one match on Google Books goes to the review and saves what is ticked', (tester) async {
    final lookup = _Lookup({'GOOGLE': [_book('Garden Plants', image: 'https://books/cover.jpg')]});
    await open(tester, lookup);
    // Google Books and ISBNdb both asked, whatever order the company has.
    expect(lookup.asked, [('GOOGLE', '9780306406157'), ('ISBNDB', '9780306406157')]);
    expect(find.text('Use these details?'), findsOneWidget);
    expect(find.text('Now: GARDEN PLANTS 2ND EDITION'), findsOneWidget);

    await tester.tap(find.byKey(const Key('use_Pages')));
    await tester.pump();
    await tester.tap(find.textContaining('Save '));
    await tester.pumpAndSettle();
    expect(saved.single, {
      'productAuthor': 'A. Tan, B. Lee',
      'productBrand': 'NATP',
      'publishMonth': 5,
      'publishYear': 2014,
      'productIsbn13': '9780306406157',
      'productIsbn10': '0306406152',
      'languageCode': 'ENG',
      'lookupSource': 'GOOGLE',
      'prodImage': 'https://files/cover.jpg',
    });
    expect(receive.uploads, ['https://books/cover.jpg']);
    tester.takeException();
  });

  testWidgets('asks ISBNdb when Google Books has nothing, and lets the user choose', (tester) async {
    final lookup = _Lookup({
      'GOOGLE': [],
      'ISBNDB': [_book('First', source: 'ISBNDB'), _book('Second', source: 'ISBNDB')],
    });
    await open(tester, lookup);
    expect([for (final (source, _) in lookup.asked) source], ['GOOGLE', 'ISBNDB']);
    expect(find.text('2 books found'), findsOneWidget);
    expect(find.text('ISBNdb'), findsNWidgets(2));
    await tester.tap(find.text('Second'));
    await tester.pumpAndSettle();
    expect(find.text('Found on ISBNdb'), findsOneWidget);
    expect(saved, isEmpty);
  });

  testWidgets('says when nothing is found and searches again by title', (tester) async {
    final lookup = _Lookup({'GOOGLE': [], 'ISBNDB': null});
    await open(tester, lookup);
    expect(find.text('No book found'), findsOneWidget);
    expect(find.text('Not available'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('book_query')), 'garden plants');
    await tester.tap(find.byTooltip('Search again'));
    await tester.pumpAndSettle();
    expect(lookup.asked.last, ('ISBNDB', 'garden plants'));
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Use these details?'), findsNothing);
  });

  testWidgets('ISBNdb is asked even when Google Books has the book, and the same ISBN is one choice', (tester) async {
    final lookup = _Lookup({
      'GOOGLE': [_book('Garden Plants'), _book('Other Book', isbn13: '9781111111111')],
      'ISBNDB': [_book('Garden Plants', source: 'ISBNDB', image: 'https://isbndb/cover.jpg')],
    });
    await open(tester, lookup);
    expect([for (final (source, _) in lookup.asked) source], ['GOOGLE', 'ISBNDB']);
    expect(find.text('2 books found'), findsOneWidget);
    expect(find.text('Google Books + ISBNdb'), findsOneWidget);
    expect(find.text('Google Books'), findsOneWidget);
  });

  testWidgets('says why ISBNdb was not asked', (tester) async {
    final lookup = _Lookup(
      {'GOOGLE': []},
      switchedOn: const ['GOOGLE'],
      isbndbOff: 'Switched off. Turn it on in Settings › Book Lookup.',
    );
    await open(tester, lookup);
    expect([for (final (source, _) in lookup.asked) source], ['GOOGLE']);
    expect(find.text('Not asked'), findsOneWidget);
    expect(find.text('Switched off. Turn it on in Settings › Book Lookup.'), findsOneWidget);
  });

  testWidgets('says when the lookup is switched off', (tester) async {
    await open(tester, _Lookup({}, switchedOn: const []));
    expect(find.text('Book lookup is off'), findsOneWidget);
  });

  group('cover from ISBNdb when Google Books has none', () {
    test('asks ISBNdb for the same ISBN and keeps what Google Books had', () async {
      final asked = <(String, String)>[];
      final google = _book('Physics', image: '');
      final isbndb = BookInfo(
        source: 'ISBNDB', title: 'Physics (2nd ed.)', isbn13: '9780306406157',
        imageUrl: 'https://images.isbndb.com/covers/61/57/9780306406157.jpg', pageCount: 900,
      );
      final book = await completeBook(google, const ['GOOGLE', 'ISBNDB'], (source, isbn) async {
        asked.add((source, isbn));
        return [isbndb];
      });
      expect(asked, [('ISBNDB', '9780306406157')]);
      expect(book.imageUrl, isbndb.imageUrl);
      expect(book.title, 'Physics');
      expect(book.pageCount, 840);
      expect(book.source, 'GOOGLE');
    });

    test('never takes a cover of another ISBN, and asks nothing when there is a cover', () async {
      final other = BookInfo(source: 'ISBNDB', title: 'Other', isbn13: '9781111111111', imageUrl: 'https://x/y.jpg');
      final book = await completeBook(_book('Physics'), const ['GOOGLE', 'ISBNDB'], (_, _) async => [other]);
      expect(book.imageUrl, isEmpty);
      var calls = 0;
      await completeBook(_book('Physics', image: 'https://g/c.jpg'), const ['GOOGLE', 'ISBNDB'], (_, _) async {
        calls++;
        return const [];
      });
      expect(calls, 0);
    });

    test('an unreachable source leaves the book as found', () async {
      final book = await completeBook(_book('Physics'), const ['GOOGLE', 'ISBNDB'], (_, _) => throw Exception('offline'));
      expect(book.title, 'Physics');
    });
  });

  testWidgets('a Google Books match without a cover gets the ISBNdb cover', (tester) async {
    final lookup = _Lookup({
      'GOOGLE': [_book('Physics')],
      'ISBNDB': [_book('Physics', source: 'ISBNDB', image: 'https://images.isbndb.com/c.jpg')],
    }, switchedOn: const ['GOOGLE', 'ISBNDB']);
    await open(tester, lookup);
    expect(lookup.asked, contains(('ISBNDB', '9780306406157')));
  });
}

