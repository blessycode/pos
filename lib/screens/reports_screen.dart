
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../widgets/shared.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      eyebrow: 'Business Intelligence',
      title: 'Executive Reports & Analytics',
      description: 'Departmental sales, stock turnover, profitability margin analysis, and cashier performance.',
      actionLabel: 'Export All Reports',
      actionIcon: Icons.download_outlined,
      onAction: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Generating unified executive report package...'), backgroundColor: AppColors.primary),
        );
      },
      child: Column(
        children: [
          SummaryRow(items: [
            ('LIFETIME SALES', Fmt.usd(DummyData.totalSales), AppColors.primary),
            ('GROSS PROFIT MARGIN', Fmt.percent(DummyData.grossMargin), const Color(0xFF8C5AC7)),
            ('INVENTORY VALUATION', Fmt.usd(DummyData.inventoryCostValue), AppColors.ink),
          ]),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, box) {
              final count = box.maxWidth > 900 ? 3 : (box.maxWidth > 560 ? 2 : 1);
              final cards = [
                _ReportCard(
                  title: 'Daily Sales & Receipts',
                  subtitle: 'Revenue breakdown by payment method (USD, EcoCash, Card, ZWG) and till shift.',
                  metric: Fmt.usd(DummyData.totalSales),
                  icon: Icons.query_stats_rounded,
                  color: AppColors.primary,
                ),
                _ReportCard(
                  title: 'Stock Valuation Report',
                  subtitle: 'Cost value and retail valuation per department, location and category.',
                  metric: Fmt.usd(DummyData.inventoryCostValue),
                  icon: Icons.inventory_2_outlined,
                  color: AppColors.info,
                ),
                _ReportCard(
                  title: 'Low Stock & Depleted Alerts',
                  subtitle: 'Critical stock levels below safety reorder threshold requiring POs.',
                  metric: '${DummyData.lowStockCount} items',
                  icon: Icons.warning_amber_rounded,
                  color: AppColors.warning,
                ),
                _ReportCard(
                  title: 'Gross Margin & Profit',
                  subtitle: 'Sales price minus product unit cost across both grocery and butchery lines.',
                  metric: Fmt.usd(DummyData.grossProfit),
                  icon: Icons.trending_up_rounded,
                  color: const Color(0xFF8C5AC7),
                ),
                _ReportCard(
                  title: 'Cashier & Till Performance',
                  subtitle: 'Total shifts, cash accuracy, transaction count and reconciliation variance.',
                  metric: '${DummyData.cashiers.length} Operators',
                  icon: Icons.badge_outlined,
                  color: const Color(0xFF008B8B),
                ),
                _ReportCard(
                  title: 'Operating Expenses Breakdown',
                  subtitle: 'Electricity, rent, wages, and packaging costs allocated by department.',
                  metric: Fmt.usd(DummyData.expenses.fold(0.0, (s, e) => s + e.amount)),
                  icon: Icons.account_balance_wallet_outlined,
                  color: AppColors.butchery,
                ),
              ];
              final rows = <Widget>[];
              for (var i = 0; i < cards.length; i += count) {
                final slice = cards.skip(i).take(count).toList();
                rows.add(
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var j = 0; j < count; j++) ...[
                          if (j > 0) const SizedBox(width: 14),
                          Expanded(child: j < slice.length ? slice[j] : const SizedBox.shrink()),
                        ],
                      ],
                    ),
                  ),
                );
                if (i + count < cards.length) rows.add(const SizedBox(height: 14));
              }
              return Column(children: rows);
            },
          ),
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.title,
    required this.subtitle,
    required this.metric,
    required this.icon,
    required this.color,
  });
  final String title, subtitle, metric;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Viewing detailed analytics for $title'), backgroundColor: color),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(11)),
                  child: Icon(icon, color: color, size: 22),
                ),
                Text(metric, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: color)),
              ],
            ),
            const SizedBox(height: 18),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 11, height: 1.35)),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
