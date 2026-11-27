import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos/main.dart';
import 'package:pos/core/theme.dart';
import 'package:pos/core/dummy_data.dart';
import 'package:pos/screens/admin_shell.dart';
import 'package:pos/screens/pos_screen.dart';
import 'package:pos/screens/receipt_screen.dart';
import 'package:pos/screens/tills_screen.dart';
import 'package:pos/screens/operations_screen.dart';

void main() {
  testWidgets('LoginScreen renders cleanly on mobile without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    try {
      await tester.pumpWidget(const PrimeChoiceApp());
      await tester.pumpAndSettle();

      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Sign in to your Prime Choice workspace.'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);
      expect(tester.takeException(), null);
    } finally {
      tester.view.resetPhysicalSize();
    }
  });

  testWidgets('AdminShell renders mobile bottom nav and KPI grid without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    try {
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const AdminShell()));
      await tester.pumpAndSettle();

      expect(find.text('Overview'), findsWidgets);
      expect(find.text('Net sales'), findsOneWidget);
      expect(find.text('Transactions'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);

      // Navigate via mobile bottom navigation bar
      await tester.tap(find.text('Sales'));
      await tester.pumpAndSettle();
      expect(find.text('Sales & Receipts'), findsOneWidget);

      await tester.tap(find.text('Stock'));
      await tester.pumpAndSettle();
      expect(find.text('Inventory & Stock'), findsOneWidget);

      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle();
      expect(find.text('Reports & Analytics'), findsOneWidget);

      expect(tester.takeException(), null);
    } finally {
      tester.view.resetPhysicalSize();
    }
  });

  testWidgets('AdminShell renders desktop sidebar without bottom nav', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    try {
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const AdminShell()));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Grocery Till'), findsOneWidget);
      expect(find.text('Butchery Till'), findsOneWidget);
      expect(tester.takeException(), null);
    } finally {
      tester.view.resetPhysicalSize();
    }
  });

  testWidgets('TillsScreen and OperationsScreen render readable segmented tabs on mobile', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    try {
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const Scaffold(body: TillsScreen())));
      await tester.pumpAndSettle();
      expect(find.text('Till Registers'), findsOneWidget);
      expect(find.text('Cashiers'), findsOneWidget);
      expect(find.text('Shift History'), findsOneWidget);

      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const Scaffold(body: OperationsScreen())));
      await tester.pumpAndSettle();
      expect(find.text('Purchases'), findsOneWidget);
      expect(find.text('Internal Transfers'), findsOneWidget);
      expect(tester.takeException(), null);
    } finally {
      tester.view.resetPhysicalSize();
    }
  });

  testWidgets('POS screen renders on mobile and desktop without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    try {
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const PosScreen(department: 'GROCERY')));
      await tester.pumpAndSettle();
      expect(find.text('Cart is empty'), findsOneWidget);
      expect(tester.takeException(), null);

      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const PosScreen(department: 'BUTCHERY')));
      await tester.pumpAndSettle();
      expect(find.text('Current order'), findsOneWidget);
      expect(find.text('Walk-in Customer'), findsOneWidget);
      expect(tester.takeException(), null);
    } finally {
      tester.view.resetPhysicalSize();
    }
  });

  testWidgets('Receipt screen displays 80mm thermal slip without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    try {
      final testSale = Sale(
        id: 'test-sale', receiptNumber: 'TEST-001', dateTime: DateTime(2026, 1, 1),
        customerName: 'Walk-in', cashierName: 'Test User', tillNumber: 'TILL-01',
        saleType: 'RETAIL', paymentMethod: 'CASH_USD', subtotal: 10, total: 10,
        department: 'GROCERY',
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ReceiptScreen(sale: testSale, onNewSale: () {}),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('PRIME CHOICE'), findsOneWidget);
      expect(find.text(testSale.receiptNumber), findsWidgets);
      expect(find.text('TOTAL USD'), findsOneWidget);
      expect(tester.takeException(), null);
    } finally {
      tester.view.resetPhysicalSize();
    }
  });
}
