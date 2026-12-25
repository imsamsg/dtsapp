import 'package:dtsretail_app/core/storage/remembered_warehouse_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dtsretail_app/features/authentication/domain/entities/company_option.dart';
import 'package:dtsretail_app/features/authentication/presentation/providers/auth_providers.dart';
import 'package:dtsretail_app/shared/widgets/company_switcher_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses a company row from /auth/companies', () {
    final company = CompanyOption.fromJson({'companyId': 'ABC', 'branchId': 'ABC1', 'roleName': null, 'isCurrent': true});
    expect(company.name, 'ABC');
    expect(company.roleName, '');
    expect(company.isCurrent, isTrue);
  });

  test('the saved default warehouse can be forgotten', () async {
    SharedPreferences.setMockInitialValues({'remembered_warehouse_code': 'W01'});
    final storage = RememberedWarehouseStorage(await SharedPreferences.getInstance());
    await storage.clear();
    expect(storage.read(), isNull);
  });

  testWidgets('lists the assigned companies and marks the current one', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          companiesProvider.overrideWith((ref) async => const [
            CompanyOption(companyId: 'BAS', branchId: 'BAS1', name: 'First Co', roleName: 'Admin', isCurrent: true),
            CompanyOption(companyId: 'XYZ', branchId: 'XYZ1', name: 'Second Co', roleName: 'Clerk', isCurrent: false),
          ]),
        ],
        child: const MaterialApp(home: Scaffold(body: CompanySwitcherSheet())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('First Co'), findsOneWidget);
    expect(find.text('Second Co'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });
}
