import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/shared/widgets/empty_results_view.dart';

void main() {
  testWidgets('renders the given message', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: EmptyResultsView(message: 'No products found.'))),
    );

    expect(find.text('No products found.'), findsOneWidget);
    expect(find.byIcon(Icons.inventory_2_outlined), findsOneWidget);
  });

  testWidgets('renders a custom icon when given one', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: EmptyResultsView(icon: Icons.search_off, message: 'Nothing here.')),
      ),
    );

    expect(find.byIcon(Icons.search_off), findsOneWidget);
    expect(find.text('Nothing here.'), findsOneWidget);
  });
}
