import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse.dart';
import 'package:dtsretail_app/shared/warehouse/warehouse_providers.dart';
import 'package:dtsretail_app/shared/widgets/warehouse_picker_sheet.dart';

const _warehouses = [
  Warehouse(code: 'BBPOS', description: 'Main Warehouse', branchCode: 'BAS1'),
  Warehouse(code: 'BBPOS2', description: 'Overflow Warehouse', branchCode: 'BAS2'),
];

Widget _buildHarness({String? selectedCode}) {
  return ProviderScope(
    overrides: [warehousesProvider('BAS').overrideWith((ref) async => _warehouses)],
    child: MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showModalBottomSheet(
                context: context,
                builder: (_) => WarehousePickerSheet(
                  companyId: 'BAS',
                  branchId: 'BAS1',
                  onWarehouseSelected: (code) => selectedCode = code,
                ),
              ),
              child: const Text('Open Sheet'),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('pre-selects the branch-matching warehouse and enables Start Count', (tester) async {
    await tester.pumpWidget(_buildHarness());
    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    expect(find.text('Select Warehouse'), findsOneWidget);
    final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Start Count'));
    expect(button.onPressed, isNotNull);
  });

  testWidgets('Cancel dismisses without navigating', (tester) async {
    await tester.pumpWidget(_buildHarness());
    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Select Warehouse'), findsNothing);
  });

  testWidgets('Start Count invokes onWarehouseSelected with the selected warehouse code', (tester) async {
    String? selected;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [warehousesProvider('BAS').overrideWith((ref) async => _warehouses)],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    builder: (_) => WarehousePickerSheet(
                      companyId: 'BAS',
                      branchId: 'BAS1',
                      onWarehouseSelected: (code) => selected = code,
                    ),
                  ),
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start Count'));
    await tester.pumpAndSettle();

    expect(selected, 'BBPOS');
  });

  testWidgets('pre-selects a remembered warehouse over the branch default', (tester) async {
    SharedPreferences.setMockInitialValues({'remembered_warehouse_code': 'BBPOS2'});
    String? selected;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [warehousesProvider('BAS').overrideWith((ref) async => _warehouses)],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    builder: (_) => WarehousePickerSheet(
                      companyId: 'BAS',
                      branchId: 'BAS1',
                      onWarehouseSelected: (code) => selected = code,
                    ),
                  ),
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start Count'));
    await tester.pumpAndSettle();

    expect(selected, 'BBPOS2');
  });
}
