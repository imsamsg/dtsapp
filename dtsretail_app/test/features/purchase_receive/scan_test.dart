import 'package:dtsretail_app/features/purchase_receive/domain/receive_models.dart';
import 'package:dtsretail_app/features/purchase_receive/domain/scan_matching.dart';
import 'package:dtsretail_app/features/purchase_receive/presentation/scan_review_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

PoLine _line(String code, String name) => PoLine.fromJson({
  'docNo': 'PO1', 'lineNo': 1, 'prodCode': code, 'prodDesc': name, 'barcode': 'B$code', 'outstandingQty': 30,
});

ScannedLine _read(String description, {String code = '', num qty = 24, num confidence = 99}) =>
    ScannedLine.fromJson({'description': description, 'code': code, 'quantity': qty, 'confidence': confidence});

void main() {
  final lines = [_line('P1', 'Glue stick 21g'), _line('P2', 'A4 notebook 80pg')];

  test('only a clearly read code match is accepted without asking', () {
    expect(matchScannedLine(_read('anything', code: 'BP2'), lines).kind, MatchKind.sure);
    expect(matchScannedLine(_read('anything', code: 'BP2', confidence: 40), lines).kind, MatchKind.check);
    final byName = matchScannedLine(_read('GLUE STK 21'), lines);
    expect(byName.kind, MatchKind.check);
    expect(byName.line!.prodCode, 'P1');
    expect(matchScannedLine(_read('Highlighter set'), lines).kind, MatchKind.none);
  });

  testWidgets('an uncertain match fills nothing until ticked', (tester) async {
    Map<String, double>? result;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await Navigator.of(context).push<Map<String, double>>(
                MaterialPageRoute(
                  builder: (_) => ScanReviewPage(
                    scanned: [_read('x', code: 'P2', qty: 5), _read('GLUE STK 21')],
                    orderLines: lines,
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use 1 line(s)'));
    await tester.pumpAndSettle();

    expect(result, {lines[1].key: 5.0});
  });
}
