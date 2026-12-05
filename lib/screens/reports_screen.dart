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

  bool _inSelectedRange(DateTime value) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final (start, end) = switch (_range) {
      'Today' => (today, today.add(const Duration(days: 1))),
      'Yesterday' => (today.subtract(const Duration(days: 1)), today),
      'This month' => (DateTime(now.year, now.month), DateTime(now.year, now.month + 1)),
      _ => (
          today.subtract(Duration(days: now.weekday - 1)),
          today.add(Duration(days: 8 - now.weekday)),
        ),
    };
    final local = value.toLocal();
    return !local.isBefore(start) && local.isBefore(end);
  }

  @override
  Widget build(BuildContext context) {
    final sales = DummyData.sales.where((s) {
      if (s.status != 'completed') return false;
      if (_dept != 'All' && s.department != _dept) return false;
      if (!_inSelectedRange(s.dateTime)) return false;
      return true;
    }).toList();
    final totalRev = sales.fold(0.0, (s, x) => s + x.total);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.report.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
        actions: [
          TextButton.icon(
            onPressed: () async {
              try {
                if (widget.report.title.contains('Inventory')) {
                  await FileExportService.saveInventoryExcel();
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
                      const SizedBox(width: 8),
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
                SummaryRow(items: [
                  ('FILTERED REVENUE', Fmt.usd(totalRev), widget.report.color),
                  ('TRANSACTIONS', '${sales.length}', AppColors.ink),
                  ('REPORT PERIOD', _range, AppColors.muted),
                ]),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Filtered Records (${sales.length})', style: AppText.sectionTitle),
                        const SizedBox(height: 10),
                        if (sales.isEmpty)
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
