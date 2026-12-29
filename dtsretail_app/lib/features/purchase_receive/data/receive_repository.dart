import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_call_guard.dart';
import '../../../core/api/dio_client.dart';
import '../domain/receive_models.dart';
import '../domain/scanned_invoice.dart';

typedef SupplierBacklog = ({String code, String name, int poCount, int pendingQty});

/// An approved order with goods still to arrive.
typedef OpenOrder = ({String docNo, DateTime? date, int lines, String currCode, double subTotal, String reference});

/// What a supplier normally invoices with. [gstRate] is null when the
/// supplier's GST code has no rate set up.
typedef SupplierTerms = ({
  String name,
  String localCurrency,
  List<String> currencies,
  String? gstCode,
  double? gstRate,
  List<double> gstRates,
  String? shipMode,
  String? creditTerm,
});

typedef ChargeCode = ({String code, String description});

typedef SupplierItemPrice = ({String currCode, double price, String discInd, double discVal});

class ReceiveRepository {
  ReceiveRepository(this._dio);

  final Dio _dio;

  Future<List<SupplierBacklog>> suppliers(String companyId, String branchId) {
    return guardApiCall(() async {
      final response = await _dio.get('/purchase/orders/outstanding-suppliers',
          queryParameters: {'companyId': companyId, 'branchId': branchId});
      return [
        for (final row in (response.data as List).cast<Map<String, dynamic>>())
          (
            code: row['suppCode'] as String,
            name: (row['suppName'] as String?) ?? row['suppCode'] as String,
            poCount: ((row['poCount'] as num?) ?? 0).toInt(),
            pendingQty: ((row['totalPendingQty'] as num?) ?? 0).toInt(),
          ),
      ];
    });
  }

  /// Every open line of the supplier. Slow for a big supplier: only for matching
  /// a photographed document, which has names rather than codes.
  Future<List<PoLine>> outstandingLines(String companyId, String branchId, String suppCode) {
    return guardApiCall(() async {
      final response = await _dio.get('/purchase/orders/outstanding-lines',
          queryParameters: {'companyId': companyId, 'branchId': branchId, 'suppCode': suppCode});
      return (response.data as List).cast<Map<String, dynamic>>().map(PoLine.fromJson).toList();
    });
  }

  /// The supplier's open orders, without their items.
  Future<List<OpenOrder>> openOrders(String companyId, String branchId, String suppCode) {
    return guardApiCall(() async {
      final page = await _linesPage(companyId, branchId, suppCode, {'size': 1});
      return [
        for (final row in (page['poOptions'] as List).cast<Map<String, dynamic>>())
          (
            docNo: row['docNo'] as String,
            date: DateTime.tryParse(_text(row['docDate'])),
            lines: ((row['lines'] as num?) ?? 0).toInt(),
            currCode: _text(row['currCode']),
            subTotal: ((row['subTotal'] as num?) ?? 0).toDouble(),
            reference: _text(row['reference']),
          ),
      ];
    });
  }

  Future<List<PoLine>> orderLines(String companyId, String branchId, String suppCode, String docNo) =>
      guardApiCall(() async => _lines(await _linesPage(companyId, branchId, suppCode, {'poFilter': docNo})));

  /// Open order lines whose code, barcode or title contains [text], on up to
  /// 50 orders, newest order first.
  Future<List<PoLine>> findLines(String companyId, String branchId, String suppCode, String text) =>
      guardApiCall(() async => _lines(await _linesPage(companyId, branchId, suppCode, {'productSearch': text, 'size': 50})));

  Future<Map<String, dynamic>> _linesPage(
    String companyId,
    String branchId,
    String suppCode,
    Map<String, dynamic> filter,
  ) async {
    final response = await _dio.get('/purchase/orders/outstanding-lines/page',
        queryParameters: {'companyId': companyId, 'branchId': branchId, 'suppCode': suppCode, ...filter});
    return response.data as Map<String, dynamic>;
  }

  static List<PoLine> _lines(Map<String, dynamic> page) =>
      (page['lines'] as List).cast<Map<String, dynamic>>().map(PoLine.fromJson).toList();

  static String _text(Object? value) => value?.toString().trim() ?? '';

  static String? _textOrNull(Object? value) => _text(value).isEmpty ? null : _text(value);

  Future<SupplierTerms> supplierTerms(String companyId, String suppCode) {
    return guardApiCall(() async {
      final code = Uri.encodeComponent(suppCode);
      final [supplierResponse, gstResponse, rateResponse] = await Future.wait([
        _dio.get('/suppliers/$companyId/$code'),
        _dio.get('/reference-codes/companygst', queryParameters: {'companyId': companyId}),
        // Any currency will do: the answer names the company's own.
        _dio.get('/fx-rates/rate', queryParameters: {'companyId': companyId, 'currencyCode': ''}),
      ]);
      final supplier = supplierResponse.data as Map<String, dynamic>;
      final local = _text(((rateResponse.data as Map<String, dynamic>)['data'] as Map<String, dynamic>)['localCurrency']);
      final rates = <String, double>{
        for (final row in (gstResponse.data as List).cast<Map<String, dynamic>>())
          if (row['value'] case final num value) _text(row['code']).toUpperCase(): value.toDouble(),
      };
      final gstCode = _textOrNull(supplier['gstCode']);
      final gstRate = gstCode == null ? 0.0 : rates[gstCode.toUpperCase()];
      return (
        name: _textOrNull(supplier['suppName']) ?? suppCode,
        localCurrency: local,
        currencies: {
          _text(supplier['currCode']),
          for (final currency in (supplier['currencies'] as List?) ?? const []) _text(currency),
          local,
        }.where((currency) => currency.isNotEmpty).toList(),
        gstCode: gstCode,
        gstRate: gstRate,
        gstRates: ({0.0, ...rates.values}.toList()..sort()),
        shipMode: _textOrNull(supplier['shipMode']),
        creditTerm: _textOrNull(supplier['creditTermId']),
      );
    });
  }

  /// Local currency per unit of [currCode], or null when none is set up.
  Future<double?> exchangeRate(String companyId, String currCode) {
    return guardApiCall(() async {
      final response =
          await _dio.get('/fx-rates/rate', queryParameters: {'companyId': companyId, 'currencyCode': currCode});
      final data = (response.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      // The server answers 1 when it has no rate, which would cost the stock wrongly.
      return data['matchType'] == 'NONE' ? null : (data['rate'] as num?)?.toDouble();
    });
  }

  Future<List<ChargeCode>> chargeCodes(String companyId) {
    return guardApiCall(() async {
      final response = await _dio.get('/reference-codes/charges', queryParameters: {'companyId': companyId});
      return [
        for (final row in (response.data as List).cast<Map<String, dynamic>>())
          (code: _text(row['code']), description: _textOrNull(row['desc']) ?? _text(row['code'])),
      ];
    });
  }

  /// What this supplier charges for a product. Null when the product is not
  /// linked to the supplier.
  Future<SupplierItemPrice?> supplierPrice(
    String companyId,
    String suppCode,
    String productTypeCode,
    String productCode,
  ) {
    return guardApiCall(() async {
      final response = await _dio.get('/product-suppliers',
          queryParameters: {'companyId': companyId, 'productCode': productCode, 'suppCode': suppCode});
      // The server matches on code alone, which other product types can share.
      final row = ((response.data as Map<String, dynamic>)['data'] as List)
          .cast<Map<String, dynamic>>()
          .where((row) => row['productTypeCode'] == productTypeCode)
          .firstOrNull;
      if (row == null) return null;
      return (
        currCode: _text(row['suppCurrCode']),
        price: ((row['suppPrice'] as num?) ?? 0).toDouble(),
        discInd: _text(row['discInd']) == r'$' ? r'$' : '%',
        discVal: ((row['discVal'] as num?) ?? 0).toDouble(),
      );
    });
  }

  /// Returns the new receive number.
  Future<String> create(Map<String, dynamic> payload, String userId) {
    return guardApiCall(() async {
      final response = await _dio.post('/purchase/receives', data: payload, options: Options(headers: {'X-User-Id': userId}));
      return ((response.data as Map<String, dynamic>)['data'] as Map<String, dynamic>)['poReceiveId'] as String;
    });
  }

  Future<void> approve(String companyId, String branchId, String id, String userId) =>
      _action('$companyId/$branchId/$id/approve', userId);

  Future<void> updateStock(String companyId, String branchId, String id, String userId) =>
      _action('$companyId/$branchId/$id/update-stock', userId);

  /// What a supplier invoice photo says, with the supplier and the products
  /// whose barcode or code is exactly each line's. Nothing is saved.
  Future<ScannedInvoice> scanInvoice(String companyId, List<int> bytes, String fileName) {
    return guardApiCall(() async {
      final response = await _dio.post(
        '/purchase/receives/scan-invoice',
        queryParameters: {'companyId': companyId},
        data: FormData.fromMap({'file': _image(bytes, fileName)}),
        // Textract takes a few seconds on a full page.
        options: Options(receiveTimeout: const Duration(seconds: 60)),
      );
      return ScannedInvoice.fromJson(response.data as Map<String, dynamic>);
    });
  }

  /// The next free product code for this month.
  Future<String> nextProductCode(String companyId) {
    return guardApiCall(() async {
      final next = await _dio.get('/inventory/products/next-code', queryParameters: {'companyId': companyId});
      return (next.data as Map<String, dynamic>)['code'] as String;
    });
  }

  /// Creates a catalogue product. [product] holds its code.
  Future<void> createProduct(Map<String, dynamic> product, String userId) {
    return guardApiCall(() async {
      await _dio.post('/inventory/products/create', data: product, options: Options(headers: {'X-User-Id': userId}));
    });
  }

  /// Stores a product photo and returns its address.
  Future<String> uploadProductPhoto(
    String companyId,
    String productTypeCode,
    String productCode,
    List<int> bytes,
    String fileName,
  ) {
    return guardApiCall(() async {
      final response = await _dio.post(
        '/uploads/s3/product-image',
        data: FormData.fromMap({
          'file': _image(bytes, fileName),
          'companyId': companyId,
          'productTypeCode': productTypeCode,
          'productCode': productCode,
        }),
      );
      return (response.data as Map<String, dynamic>)['fileUrl'] as String;
    });
  }

  /// Copies a picture from the web (a book cover) to the product pictures and
  /// returns its address.
  Future<String> uploadProductImageFrom(String companyId, String productTypeCode, String productCode, String imageUrl) {
    return guardApiCall(() async {
      final response = await _dio.post('/uploads/s3/remote-product-image', data: {
        'companyId': companyId,
        'productTypeCode': productTypeCode,
        'productCode': productCode,
        'imageUrl': imageUrl,
      });
      return (response.data as Map<String, dynamic>)['fileUrl'] as String;
    });
  }

  static MultipartFile _image(List<int> bytes, String fileName) => MultipartFile.fromBytes(
    bytes,
    filename: fileName,
    contentType: DioMediaType('image', fileName.toLowerCase().endsWith('.png') ? 'png' : 'jpeg'),
  );

  Future<void> _action(String path, String userId) {
    return guardApiCall(() async {
      await _dio.post('/purchase/receives/$path', options: Options(headers: {'X-User-Id': userId}));
    });
  }
}

final receiveRepositoryProvider = Provider((ref) => ReceiveRepository(ref.watch(dioClientProvider)));

final suppliersToReceiveProvider = FutureProvider.autoDispose
    .family<List<SupplierBacklog>, ({String companyId, String branchId})>(
      (ref, b) => ref.watch(receiveRepositoryProvider).suppliers(b.companyId, b.branchId),
    );

typedef SupplierKey = ({String companyId, String branchId, String suppCode});

final supplierTermsProvider = FutureProvider.autoDispose.family<SupplierTerms, SupplierKey>(
  (ref, s) => ref.watch(receiveRepositoryProvider).supplierTerms(s.companyId, s.suppCode),
);

final openOrdersProvider = FutureProvider.autoDispose.family<List<OpenOrder>, SupplierKey>(
  (ref, s) => ref.watch(receiveRepositoryProvider).openOrders(s.companyId, s.branchId, s.suppCode),
);

final chargeCodesProvider = FutureProvider.autoDispose.family<List<ChargeCode>, String>(
  (ref, companyId) => ref.watch(receiveRepositoryProvider).chargeCodes(companyId),
);
