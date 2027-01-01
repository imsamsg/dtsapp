import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:dtsretail_app/features/quick_add/data/quick_add_storage.dart';
import 'package:dtsretail_app/features/quick_add/domain/quick_add.dart';
import 'package:dtsretail_app/features/quick_add/presentation/quick_add_providers.dart';
import 'package:dtsretail_app/features/stock_count/data/mappers/stock_count_mapper.dart';
import 'package:dtsretail_app/features/stock_count/data/models/stock_count_line_dto.dart';
import 'package:dtsretail_app/features/stock_count/domain/entities/stock_count_line.dart';
import 'package:dtsretail_app/features/stock_pick/data/datasource/remote/stock_pick_remote_datasource.dart';
import 'package:dtsretail_app/features/stock_pick/data/repository/stock_pick_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support.dart';

StockCountLine _line(double qty, [Map<String, double> shelves = const {}]) => StockCountLine(
  productCode: 'BK1',
  productTypeCode: 'BOOK',
  productTitle: 'x',
  priceWithGst: 1,
  cost: 1,
  countQty: qty,
  shelves: [for (final e in shelves.entries) CountShelf(shelfId: e.key, quantity: e.value)],
);

Map<String, double> _shelves(StockCountLine line) => {for (final s in line.shelves) s.shelfId: s.quantity};

void main() {
  group('pick', () {
    Future<List<dynamic>> savedLines(List<Map<String, dynamic>> stored) async {
      final server = FakeServer()..picks['IP1'] = stored;
      final repository = StockPickRepositoryImpl(StockPickRemoteDatasource(Dio()..httpClientAdapter = server));
      final pick = await repository.getDetail(companyId: 'BAS', branchId: 'BAS1', stockPickId: 'IP1');
      await repository.update(
        companyId: 'BAS',
        branchId: 'BAS1',
        stockPickId: 'IP1',
        whseCode: 'MAIN',
        lines: addToPickLines(pick.lines, product, 2),
      );
      expect(server.sent('POST', 'delete-terminal-item'), isEmpty);
      return (server.sent('PUT').single.body as Map)['details'] as List;
    }

    test('adds the quantity to the line the product has, keeping its number', () async {
      final lines = await savedLines([pickLine(1, 'OTHER', 4), pickLine(2, 'BK1', 3)]);
      expect([for (final l in lines) (l['productCode'], l['lineNo'], l['qty'])], [('OTHER', 1, 4), ('BK1', 2, 5)]);
    });

    test('appends a new line with lineNo 0 and sends all lines', () async {
      final lines = await savedLines([pickLine(1, 'OTHER', 4)]);
      expect([for (final l in lines) (l['productCode'], l['lineNo'], l['qty'])], [('OTHER', 1, 4), ('BK1', 0, 2)]);
    });
  });

  group('count shelves', () {
    test('the same shelf adds up, whatever its case', () {
      final lines = addToCountLines([_line(4, {'A1': 4})], product, 'a1', 1);
      expect(_shelves(lines.single), {'A1': 5});
      expect(lines.single.countQty, 5);
    });

    test('another shelf gets its own entry and the count is their sum', () {
      final lines = addToCountLines([_line(4, {'A1': 4})], product, 'A2', 2);
      expect(_shelves(lines.single), {'A1': 4, 'A2': 2});
      expect(lines.single.countQty, 6);
    });

    test('a quantity counted without a shelf moves to the shelf, not lost', () {
      final lines = addToCountLines([_line(3)], product, 'A1', 1);
      expect(_shelves(lines.single), {'A1': 4});
      expect(lines.single.countQty, 4);
      expect(shelfStand([_line(3)], product, 'A1'), (onShelf: 0.0, unshelved: 3.0));
    });

    test('editing the total keeps the shelves adding up to it', () {
      final line = _line(5, {'A1': 4, 'A2': 1});
      expect(_shelves(line.copyWith(countQty: 7)), {'A1': 4, 'A2': 3});
      expect(_shelves(line.copyWith(countQty: 2)), {'A1': 2});
      expect(_shelves(line.copyWith(compQty: 9)), {'A1': 4, 'A2': 1});
      expect(_shelves(line.copyWith(countQty: 0)), isEmpty);
    });

    test('shelves survive the round trip through JSON', () {
      final dto = StockCountLineDtoMapper.fromDomain(_line(6, {'A1': 4, 'B4': 2}));
      final json = jsonDecode(jsonEncode(dto.toJson())) as Map<String, dynamic>;
      expect(json['shelves'], [
        {'shelfId': 'A1', 'quantity': 4.0},
        {'shelfId': 'B4', 'quantity': 2.0},
      ]);
      final back = StockCountLineDto.fromJson(json).toDomain();
      expect(_shelves(back), {'A1': 4, 'B4': 2});
      expect(back.countQty, 6);
    });

    test('a line without shelves leaves the field out', () {
      expect(StockCountLineDtoMapper.fromDomain(_line(6)).toJson(), isNot(contains('shelves')));
    });
  });

  group('kept document', () {
    const doc = QuickAddDoc(type: QuickAddType.count, docNo: 'SC1', warehouse: 'ORCH', shelf: 'A1', itemCount: 2);
    const branch = (companyId: 'BAS', branchId: 'BAS1');

    setUp(() => SharedPreferences.setMockInitialValues({}));

    Future<QuickAddNotifier> notifier([QuickAddBranch of = branch]) async {
      final result = QuickAddNotifier(of);
      await result.ready;
      return result;
    }

    test('stays after a restart, for its company and branch only', () async {
      await (await notifier()).added(doc, pin: true);

      final again = await notifier();
      // ignore: invalid_use_of_protected_member
      final state = again.state;
      expect(state.pin!.toJson(), doc.toJson());
      expect(state.recent.single.docNo, 'SC1');
      final prefs = await SharedPreferences.getInstance();
      expect(QuickAddStorage(prefs, 'BAS.BAS2').readPin(), isNull);
    });

    test('is forgotten when switched off', () async {
      final first = await notifier();
      await first.added(doc, pin: true);
      await first.forgetPin();

      // ignore: invalid_use_of_protected_member
      expect((await notifier()).state.pin, isNull);
    });

    test('keeps the last three documents, latest first', () async {
      final n = await notifier();
      for (final no in ['1', '2', '3', '4']) {
        await n.added(QuickAddDoc(type: QuickAddType.pick, docNo: no, warehouse: 'MAIN'), pin: false);
      }
      // ignore: invalid_use_of_protected_member
      expect([for (final d in n.state.recent) d.docNo], ['4', '3', '2']);
    });
  });
}
