import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../core/file_export_service.dart';
import '../core/api_service.dart';
import '../widgets/shared.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final totalExpenses = DummyData.expenses.fold(0.0, (s, e) => s + e.amount);
    final totalCredit = DummyData.customers.fold(0.0, (s, c) => s + c.outstandingBalance);
    final totalPayable = DummyData.suppliers.fold(0.0, (s, sup) => s + sup.balanceOwed);

    final reportDefs = [
      _ReportDef(
        title: 'Daily Sales & Receipts',
        subtitle: 'Revenue by payment method & till shift',
        metric: Fmt.usd(DummyData.totalSales),
        icon: Icons.query_stats_rounded,
        color: AppColors.primary,
      ),
      _ReportDef(
        title: 'Inventory Valuation',
        subtitle: 'Cost & retail value across departments',
        metric: Fmt.usd(DummyData.inventoryCostValue),
        icon: Icons.inventory_2_outlined,
        color: AppColors.info,
      ),
      _ReportDef(
        title: 'Gross Margin & Profit',
        subtitle: 'Margin by department and product line',
        metric: Fmt.percent(DummyData.grossMargin),
        icon: Icons.trending_up_rounded,
        color: const Color(0xFF7C3AED),
      ),
      _ReportDef(
        title: 'Cashier & Till Performance',
        subtitle: 'Shifts, accuracy and drawer variances',
        metric: '${DummyData.cashiers.length} Operators',
        icon: Icons.badge_outlined,
        color: const Color(0xFF0D9488),
      ),
      _ReportDef(
        title: 'Operating Expenses',
        subtitle: 'Utilities, rent, wages & allocations',
        metric: Fmt.usd(totalExpenses),
        icon: Icons.account_balance_wallet_outlined,
        color: AppColors.butchery,
      ),
      _ReportDef(
        title: 'Purchases & Procurement',
        subtitle: 'Purchase orders, received stock and procurement value',
        metric: Fmt.usd(DummyData.purchases.fold(0.0, (sum, purchase) => sum + purchase.total)),
        icon: Icons.shopping_cart_checkout_outlined,
        color: AppColors.info,
      ),
      _ReportDef(
        title: 'Customer Credit',
        subtitle: 'Receivables & credit limit utilization',
        metric: Fmt.usd(totalCredit),
        icon: Icons.people_outline,
        color: AppColors.warning,
      ),
      _ReportDef(
        title: 'Supplier Accounts Payable',
        subtitle: 'Balances owed & vendor settlements',
        metric: Fmt.usd(totalPayable),
        icon: Icons.local_shipping_outlined,
        color: AppColors.error,
      ),
    ];

    return ScreenFrame(
      eyebrow: 'Business Intelligence',
      title: 'Reports & Analytics',
      description: 'Compact executive reporting across sales, margins, inventory and cash.',
      actionLabel: 'Export Package',
      actionIcon: Icons.download_outlined,
      onAction: () => _chooseExport(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ResponsiveKpiGrid(
            mobileColumns: 2,
            desktopColumns: 4,
            cards: [
              KpiCard(label: 'Net sales', value: Fmt.usd(DummyData.totalSales), icon: Icons.payments_outlined, color: AppColors.primary),
              KpiCard(label: 'Gross margin', value: Fmt.percent(DummyData.grossMargin), icon: Icons.trending_up, color: const Color(0xFF7C3AED)),
              KpiCard(label: 'Stock value', value: Fmt.usd(DummyData.inventoryCostValue), icon: Icons.warehouse_outlined, color: AppColors.info),
              KpiCard(label: 'Expenses', value: Fmt.usd(totalExpenses), icon: Icons.receipt_outlined, color: AppColors.butchery),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          const Text('Available Reports', style: AppText.sectionTitle),
          const SizedBox(height: AppSpacing.sm),

          // Compact Interactive Report List Tiles (no oversized empty boxes!)
          Card(
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: reportDefs.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final r = reportDefs[i];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: r.color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(r.icon, color: r.color, size: 20),
                  ),
                  title: Text(r.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.ink)),
                  subtitle: Text(r.subtitle, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(r.metric, style: AppText.money.copyWith(color: r.color)),
                      const SizedBox(width: 6),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 20),
                    ],
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ReportDetailScreen(report: r)),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _chooseExport(BuildContext context) async {
  final type = await showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('Download Excel report'),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, 'sales'),
          child: const ListTile(leading: Icon(Icons.receipt_long_outlined), title: Text('Sales journal (.xlsx)')),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, 'inventory'),
          child: const ListTile(leading: Icon(Icons.inventory_2_outlined), title: Text('Inventory valuation (.xlsx)')),
        ),
      ],
    ),
  );
  if (type == null) return;
  try {
    if (type == 'inventory') {
      await FileExportService.saveInventoryExcel();
    } else {
      await FileExportService.saveSalesExcel();
    }
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Excel file saved.'), backgroundColor: AppColors.primary));
  } on ApiException catch (error) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message), backgroundColor: AppColors.error));
  }
}

class _ReportDef {
  const _ReportDef({
    required this.title,
    required this.subtitle,
    required this.metric,
    required this.icon,
    required this.color,
  });
  final String title, subtitle, metric;
  final IconData icon;
  final Color color;
}

class ReportDetailScreen extends StatefulWidget {
  const ReportDetailScreen({super.key, required this.report});
  final _ReportDef report;

  @override
  State<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends State<ReportDetailScreen> {
  String _range = 'This week';
  String _dept = 'All';

  (DateTime, DateTime) _selectedBounds() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return switch (_range) {
      'Today' => (today, today.add(const Duration(days: 1))),
      'Yesterday' => (today.subtract(const Duration(days: 1)), today),
      'This month' => (DateTime(now.year, now.month), DateTime(now.year, now.month + 1)),
      _ => (
          today.subtract(Duration(days: now.weekday - 1)),
          today.add(Duration(days: 8 - now.weekday)),
        ),
    };
  }

  String _dateParam(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  bool _inSelectedRange(DateTime value) {
    final (start, end) = _selectedBounds();
    final local = value.toLocal();
    return !local.isBefore(start) && local.isBefore(end);
  }

  @override
  Widget build(BuildContext context) {
    final isInventory = widget.report.title == 'Inventory Valuation';
    final isGrossProfit = widget.report.title == 'Gross Margin & Profit';
    final isCashier = widget.report.title == 'Cashier & Till Performance';
    final isExpenses = widget.report.title == 'Operating Expenses';
    final isPurchases = widget.report.title == 'Purchases & Procurement';
    final isCustomerCredit = widget.report.title == 'Customer Credit';
    final isSupplierPayable = widget.report.title == 'Supplier Accounts Payable';
    final isSnapshot = isInventory || isCustomerCredit || isSupplierPayable;
    final products = DummyData.products.where((p) {
      if (!p.isActive || p.stock <= 0) return false;
      if (_dept != 'All' && p.department != _dept) return false;
      return true;
    }).toList();
    final inventoryCostValue = products.fold<double>(
      0,
      (sum, product) => sum + product.stock * product.costPrice,
    );
    final inventoryRetailValue = products.fold<double>(
      0,
      (sum, product) => sum + product.stock * product.retailPrice,
    );
    final inventoryUnits = products.fold<double>(
      0,
      (sum, product) => sum + product.stock,
    );
    final sales = DummyData.sales.where((s) {
      if (s.status != 'completed') return false;
      if (_dept != 'All' && s.department != _dept) return false;
      if (!_inSelectedRange(s.dateTime)) return false;
      return true;
    }).toList();
    final totalRev = sales.fold(0.0, (s, x) => s + x.total);
    final profitByProduct = <String, ({String name, double quantity, double revenue, double cost})>{};
    for (final sale in sales) {
      final discountFactor = sale.subtotal > 0
          ? (sale.subtotal - sale.discount) / sale.subtotal
          : 1.0;
      for (final item in sale.items) {
        final product = DummyData.products.where((p) => p.id == item.productId).firstOrNull;
        final unitCost = item.unitCostPrice ?? product?.costPrice ?? 0;
        final lineRevenue = item.unitPrice * item.quantity * discountFactor;
        final lineCost = unitCost * item.quantity;
        final previous = profitByProduct[item.productId];
        profitByProduct[item.productId] = (
          name: item.productName,
          quantity: (previous?.quantity ?? 0) + item.quantity,
          revenue: (previous?.revenue ?? 0) + lineRevenue,
          cost: (previous?.cost ?? 0) + lineCost,
        );
      }
    }
    final profitRows = profitByProduct.values.toList()
      ..sort((a, b) => (b.revenue - b.cost).compareTo(a.revenue - a.cost));
    final netSales = sales.fold<double>(
      0,
      (sum, sale) => sum + sale.subtotal - sale.discount,
    );
    final costOfGoods = profitRows.fold<double>(0, (sum, row) => sum + row.cost);
    final grossProfit = netSales - costOfGoods;
    final grossMargin = netSales > 0 ? grossProfit / netSales * 100 : 0.0;

    final expenses = DummyData.expenses.where((expense) {
      if (!_inSelectedRange(expense.date)) return false;
      if (_dept == 'GROCERY' && expense.allocation != 'Grocery') return false;
      if (_dept == 'BUTCHERY' && expense.allocation != 'Butchery') return false;
      return true;
    }).toList();
    final totalExpenses = expenses.fold<double>(0, (sum, expense) => sum + expense.amount);
    final purchases = DummyData.purchases.where((purchase) {
      if (!_inSelectedRange(purchase.date)) return false;
      if (_dept != 'All' && purchase.department != _dept) return false;
      return true;
    }).toList();
    final purchaseValue = purchases.fold<double>(0, (sum, purchase) => sum + purchase.total);
    final receivedPurchases = purchases.where((purchase) => purchase.status.toLowerCase() == 'received').length;
    final purchaseItems = purchases.fold<int>(0, (sum, purchase) => sum + purchase.itemCount);

    final cashierRows = <String, ({double sales, int transactions, int shifts, double variance})>{};
    for (final sale in sales) {
      final previous = cashierRows[sale.cashierName];
      cashierRows[sale.cashierName] = (
        sales: (previous?.sales ?? 0) + sale.total,
        transactions: (previous?.transactions ?? 0) + 1,
        shifts: previous?.shifts ?? 0,
        variance: previous?.variance ?? 0,
      );
    }
    final sessions = DummyData.cashSessions.where((session) {
      if (!_inSelectedRange(session.openedAt)) return false;
      if (_dept != 'All' && session.department != _dept) return false;
      return true;
    });
    for (final session in sessions) {
      final name = session.operatorName?.trim().isNotEmpty == true
          ? session.operatorName!.trim()
          : 'Unknown cashier';
      final previous = cashierRows[name];
      cashierRows[name] = (
        sales: previous?.sales ?? 0,
        transactions: previous?.transactions ?? 0,
        shifts: (previous?.shifts ?? 0) + 1,
        variance: (previous?.variance ?? 0) + (session.variance ?? 0.0).abs(),
      );
    }
    final cashierPerformance = cashierRows.entries.toList()
      ..sort((a, b) => b.value.sales.compareTo(a.value.sales));
    final totalVariance = cashierPerformance.fold<double>(0, (sum, row) => sum + row.value.variance);
    final outstandingCredit = DummyData.customers.fold<double>(0, (sum, customer) => sum + customer.outstandingBalance);
    final totalCreditLimit = DummyData.customers.fold<double>(0, (sum, customer) => sum + customer.creditLimit);
    final creditCustomers = DummyData.customers.where((customer) => customer.outstandingBalance > 0).toList()
      ..sort((a, b) => b.outstandingBalance.compareTo(a.outstandingBalance));
    final suppliersOwed = DummyData.suppliers.where((supplier) => supplier.balanceOwed > 0).toList()
      ..sort((a, b) => b.balanceOwed.compareTo(a.balanceOwed));
    final totalPayable = suppliersOwed.fold<double>(0, (sum, supplier) => sum + supplier.balanceOwed);

    final List<(String, String, Color)> summaryItems;
    final String recordsTitle;
    if (isInventory) {
      summaryItems = [
        ('COST VALUE', Fmt.usd(inventoryCostValue), widget.report.color),
        ('RETAIL VALUE', Fmt.usd(inventoryRetailValue), AppColors.primary),
        ('STOCK QUANTITY', Fmt.qty(inventoryUnits), AppColors.ink),
      ];
      recordsTitle = 'Stock Valuation (${products.length} products)';
    } else if (isGrossProfit) {
      summaryItems = [
        ('NET SALES', Fmt.usd(netSales), AppColors.primary),
        ('COST OF GOODS', Fmt.usd(costOfGoods), AppColors.warning),
        ('GROSS PROFIT', Fmt.usd(grossProfit), widget.report.color),
        ('GROSS MARGIN', Fmt.percent(grossMargin), AppColors.ink),
      ];
      recordsTitle = 'Profit by Product (${profitRows.length})';
    } else if (isCashier) {
      summaryItems = [
        ('SALES', Fmt.usd(totalRev), widget.report.color),
        ('TRANSACTIONS', '${sales.length}', AppColors.ink),
        ('CASHIERS', '${cashierPerformance.length}', AppColors.info),
        ('ABS. VARIANCE', Fmt.usd(totalVariance), AppColors.warning),
      ];
      recordsTitle = 'Cashier Performance (${cashierPerformance.length})';
    } else if (isExpenses) {
      summaryItems = [
        ('TOTAL EXPENSES', Fmt.usd(totalExpenses), widget.report.color),
        ('ENTRIES', '${expenses.length}', AppColors.ink),
        ('REPORT PERIOD', _range, AppColors.muted),
      ];
      recordsTitle = 'Expense Entries (${expenses.length})';
    } else if (isPurchases) {
      summaryItems = [
        ('PROCUREMENT VALUE', Fmt.usd(purchaseValue), widget.report.color),
        ('PURCHASE ORDERS', '${purchases.length}', AppColors.ink),
        ('RECEIVED', '$receivedPurchases', AppColors.success),
        ('ITEM LINES', '$purchaseItems', AppColors.info),
      ];
      recordsTitle = 'Purchase Orders (${purchases.length})';
    } else if (isCustomerCredit) {
      summaryItems = [
        ('OUTSTANDING', Fmt.usd(outstandingCredit), widget.report.color),
        ('CREDIT LIMITS', Fmt.usd(totalCreditLimit), AppColors.info),
        ('ACCOUNTS OWING', '${creditCustomers.length}', AppColors.ink),
      ];
      recordsTitle = 'Customer Balances (${creditCustomers.length})';
    } else if (isSupplierPayable) {
      summaryItems = [
        ('TOTAL PAYABLE', Fmt.usd(totalPayable), widget.report.color),
        ('SUPPLIERS OWED', '${suppliersOwed.length}', AppColors.ink),
        ('ACTIVE SUPPLIERS', '${DummyData.suppliers.where((supplier) => supplier.isActive).length}', AppColors.info),
      ];
      recordsTitle = 'Supplier Balances (${suppliersOwed.length})';
    } else {
      summaryItems = [
        ('FILTERED REVENUE', Fmt.usd(totalRev), widget.report.color),
        ('TRANSACTIONS', '${sales.length}', AppColors.ink),
        ('REPORT PERIOD', _range, AppColors.muted),
      ];
      recordsTitle = 'Filtered Records (${sales.length})';
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.report.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
        actions: [
          TextButton.icon(
            onPressed: () async {
              try {
                if (widget.report.title.contains('Inventory')) {
                  await FileExportService.saveInventoryExcel();
                } else if (widget.report.title == 'Gross Margin & Profit') {
                  final (start, end) = _selectedBounds();
                  await FileExportService.saveGrossProfitExcel(
                    start: _dateParam(start),
                    end: _dateParam(end),
                    department: _dept,
                  );
                } else if (isCashier || isExpenses || isPurchases || isCustomerCredit || isSupplierPayable) {
                  final (start, end) = _selectedBounds();
                  final type = isCashier
                      ? 'cashiers'
                      : isExpenses
                          ? 'expenses'
                          : isPurchases
                              ? 'purchases'
                              : isCustomerCredit
                                  ? 'credit'
                                  : 'suppliers';
                  await FileExportService.saveManagementReportExcel(
                    type: type,
                    start: _dateParam(start),
                    end: _dateParam(end),
                    department: _dept,
                  );
                } else {
                  await FileExportService.saveSalesExcel();
                }
              } on ApiException catch (error) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message), backgroundColor: AppColors.error));
                return;
              }
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Exported ${widget.report.title} ($_range · $_dept)'), backgroundColor: AppColors.primary),
              );
            },
            icon: const Icon(Icons.download_outlined, size: 18),
            label: const Text('Export'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      if (!isSnapshot)
                        ...['Today', 'Yesterday', 'This week', 'This month'].map((r) {
                          final active = _range == r;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(r, style: TextStyle(fontSize: 11, color: active ? Colors.white : AppColors.ink)),
                              selected: active,
                              backgroundColor: Colors.white,
                              selectedColor: AppColors.primary,
                              side: BorderSide(color: active ? AppColors.primary : AppColors.border),
                              onSelected: (_) => setState(() => _range = r),
                            ),
                          );
                        }),
                      if (!isSnapshot) const SizedBox(width: 8),
                      if (!isCustomerCredit && !isSupplierPayable)
                        ...[('All', 'All Depts'), ('GROCERY', 'Grocery'), ('BUTCHERY', 'Butchery')].map((d) {
                        final active = _dept == d.$1;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(d.$2, style: TextStyle(fontSize: 11, color: active ? Colors.white : AppColors.ink)),
                            selected: active,
                            backgroundColor: Colors.white,
                            selectedColor: AppColors.darkForest,
                            side: BorderSide(color: active ? AppColors.darkForest : AppColors.border),
                            onSelected: (_) => setState(() => _dept = d.$1),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SummaryRow(items: summaryItems),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(recordsTitle, style: AppText.sectionTitle),
                        const SizedBox(height: 10),
                        if (isInventory && products.isEmpty)
                          const EmptyState(
                            icon: Icons.inventory_2_outlined,
                            title: 'No stock products for selected department',
                          )
                        else if (isInventory)
                          ...products.map((product) {
                            final costValue = product.stock * product.costPrice;
                            final retailValue = product.stock * product.retailPrice;
                            return Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: const BoxDecoration(
                                border: Border(top: BorderSide(color: AppColors.borderLight)),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          product.name,
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                        ),
                                        Text(
                                          '${product.sku} · ${product.stockDisplay} · Cost ${Fmt.usd(product.costPrice)} each',
                                          style: const TextStyle(fontSize: 11, color: AppColors.muted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(Fmt.usd(costValue), style: AppText.money),
                                      Text(
                                        'Retail ${Fmt.usd(retailValue)}',
                                        style: const TextStyle(fontSize: 11, color: AppColors.muted),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          })
                        else if (isGrossProfit && profitRows.isEmpty)
                          const EmptyState(
                            icon: Icons.trending_up_rounded,
                            title: 'No completed sales for selected filters',
                          )
                        else if (isGrossProfit)
                          ...profitRows.map((row) {
                            final profit = row.revenue - row.cost;
                            final margin = row.revenue > 0 ? profit / row.revenue * 100 : 0.0;
                            return Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: const BoxDecoration(
                                border: Border(top: BorderSide(color: AppColors.borderLight)),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          row.name,
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                        ),
                                        Text(
                                          '${Fmt.qty(row.quantity)} sold · Sales ${Fmt.usd(row.revenue)} · Cost ${Fmt.usd(row.cost)}',
                                          style: const TextStyle(fontSize: 11, color: AppColors.muted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(Fmt.usd(profit), style: AppText.money),
                                      Text(
                                        '${Fmt.percent(margin)} margin',
                                        style: const TextStyle(fontSize: 11, color: AppColors.muted),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          })
                        else if (isCashier && cashierPerformance.isEmpty)
                          const EmptyState(icon: Icons.badge_outlined, title: 'No cashier activity for selected filters')
                        else if (isCashier)
                          ...cashierPerformance.map((entry) => Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.borderLight))),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(entry.key, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                          Text(
                                            '${entry.value.transactions} transactions · ${entry.value.shifts} shifts · Variance ${Fmt.usd(entry.value.variance)}',
                                            style: const TextStyle(fontSize: 11, color: AppColors.muted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(Fmt.usd(entry.value.sales), style: AppText.money),
                                  ],
                                ),
                              ))
                        else if (isExpenses && expenses.isEmpty)
                          const EmptyState(icon: Icons.account_balance_wallet_outlined, title: 'No expenses for selected filters')
                        else if (isExpenses)
                          ...expenses.map((expense) => Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.borderLight))),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(expense.description, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                          Text(
                                            '${Fmt.date(expense.date)} · ${expense.category} · ${expense.allocation} · ${expense.paymentMethod}',
                                            style: const TextStyle(fontSize: 11, color: AppColors.muted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(Fmt.usd(expense.amount), style: AppText.money),
                                  ],
                                ),
                              ))
                        else if (isPurchases && purchases.isEmpty)
                          const EmptyState(icon: Icons.shopping_cart_checkout_outlined, title: 'No purchases for selected filters')
                        else if (isPurchases)
                          ...purchases.map((purchase) => Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.borderLight))),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('${purchase.poNumber} · ${purchase.supplierName}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                          Text(
                                            '${purchase.receivedDate} · ${purchase.destination} · ${purchase.itemCount} items · ${purchase.status}',
                                            style: const TextStyle(fontSize: 11, color: AppColors.muted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(Fmt.usd(purchase.total), style: AppText.money),
                                  ],
                                ),
                              ))
                        else if (isCustomerCredit && creditCustomers.isEmpty)
                          const EmptyState(icon: Icons.people_outline, title: 'No customers have outstanding credit')
                        else if (isCustomerCredit)
                          ...creditCustomers.map((customer) {
                            final available = (customer.creditLimit - customer.outstandingBalance)
                                .clamp(0.0, double.infinity)
                                .toDouble();
                            final utilization = customer.creditLimit > 0
                                ? customer.outstandingBalance / customer.creditLimit * 100
                                : 0.0;
                            return Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.borderLight))),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(customer.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                        Text(
                                          'Limit ${Fmt.usd(customer.creditLimit)} · Available ${Fmt.usd(available)} · ${Fmt.percent(utilization)} used',
                                          style: const TextStyle(fontSize: 11, color: AppColors.muted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(Fmt.usd(customer.outstandingBalance), style: AppText.money),
                                ],
                              ),
                            );
                          })
                        else if (isSupplierPayable && suppliersOwed.isEmpty)
                          const EmptyState(icon: Icons.local_shipping_outlined, title: 'No supplier balances are outstanding')
                        else if (isSupplierPayable)
                          ...suppliersOwed.map((supplier) => Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.borderLight))),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(supplier.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                          Text(
                                            '${supplier.code}${supplier.phone?.isNotEmpty == true ? ' · ${supplier.phone}' : ''}',
                                            style: const TextStyle(fontSize: 11, color: AppColors.muted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(Fmt.usd(supplier.balanceOwed), style: AppText.money),
                                  ],
                                ),
                              ))
                        else if (sales.isEmpty)
                          const EmptyState(icon: Icons.bar_chart_outlined, title: 'No records for selected filters')
                        else
                          ...sales.map((s) => Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.borderLight))),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('${s.receiptNumber} · ${s.customerName}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                          Text('${Fmt.dateTime(s.dateTime)} · ${s.paymentMethod}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                                        ],
                                      ),
                                    ),
                                    Text(Fmt.usd(s.total), style: AppText.money),
                                  ],
                                ),
                              )),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
