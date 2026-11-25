import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos/main.dart';
import 'package:pos/core/dummy_data.dart';
import 'package:pos/screens/admin_shell.dart';
import 'package:pos/screens/pos_screen.dart';
import 'package:pos/screens/receipt_screen.dart';

void main() {
  testWidgets('App renders LoginScreen with brand elements and sign in', (tester) async {
    await tester.pumpWidget(const PrimeChoiceApp());
    expect(find.text('Prime Choice'), findsWidgets);
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('AdminShell renders navigation and dashboard metrics', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AdminShell(),
      ),
    );
    expect(find.text('Business overview'), findsWidgets);
    expect(find.text('Net sales'), findsOneWidget);
    expect(find.text('Transactions'), findsOneWidget);
  });

  testWidgets('POS screen renders product list, cart, and totals', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PosScreen(department: 'GROCERY'),
      ),
    );
    expect(find.text('Current order'), findsOneWidget);
    expect(find.text('Walk-in Customer'), findsOneWidget);
    expect(find.text('Cart is empty'), findsOneWidget);
  });

  testWidgets('Receipt screen displays 80mm thermal slip with totals and metadata', (tester) async {
    final testSale = Sale(
      id: 'test', receiptNumber: 'TEST-001', dateTime: DateTime(2026, 1, 1),
      customerName: 'Walk-in', cashierName: 'Test User', tillNumber: 'TILL-01',
      saleType: 'RETAIL', paymentMethod: 'CASH_USD', subtotal: 10, total: 10,
      department: 'GROCERY',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ReceiptScreen(
          sale: testSale,
          onNewSale: () {},
        ),
      ),
    );
    expect(find.text('PRIME CHOICE'), findsOneWidget);
    expect(find.text(testSale.receiptNumber), findsWidgets);
    expect(find.text('TOTAL USD'), findsOneWidget);
  });
}
