import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../core/api_service.dart';
import '../widgets/shared.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});
  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  String _query = '';
  String _categoryFilter = 'All';

  List<Expense> get _filtered {
    return DummyData.expenses.where((e) {
      if (_categoryFilter != 'All' && e.category != _categoryFilter) return false;
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        return e.description.toLowerCase().contains(q) ||
            e.reference.toLowerCase().contains(q) ||
            e.category.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }

  void _recordExpense() async {
    final result = await showFormDialog(
      context,
      'Record Business Expense',
      ['Category', 'Amount (USD)', 'Payment Method', 'Allocation', 'Description', 'Reference Code'],
      dropdownFields: ['Category', 'Payment Method', 'Allocation'],
      dropdownOptions: {
        'Category': ['Electricity', 'Packaging', 'Transport', 'Wages', 'Maintenance', 'Rent', 'Office Supplies', 'Security'],
        'Payment Method': ['Cash USD', 'Bank Transfer', 'EcoCash', 'Card/Swipe'],
        'Allocation': ['Business-Wide', 'Grocery', 'Butchery'],
      },
      saveLabel: 'Save Expense',
    );

    if (result != null && result['Amount (USD)']?.isNotEmpty == true) {
      final amount = double.tryParse(result['Amount (USD)'] ?? '0') ?? 0;
      if (amount <= 0) return;
      try {
        await ApiService.instance.createExpense(
          category: result['Category'] ?? 'Electricity',
          amount: amount,
          paymentMethod: result['Payment Method'] ?? 'Cash USD',
          allocation: result['Allocation'] ?? 'Business-Wide',
          description: result['Description'] ?? '',
          reference: result['Reference Code'] ?? '',
        );
        if (!mounted) return;
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Expense saved to the database'), backgroundColor: AppColors.primary),
        );
      } on ApiException catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message), backgroundColor: AppColors.error),
        );
      }
    }
  }

  IconData _catIcon(String cat) => switch (cat) {
        'Electricity' => Icons.bolt_outlined,
        'Packaging' => Icons.inventory_2_outlined,
        'Transport' => Icons.local_shipping_outlined,
        'Wages' => Icons.people_outline,
        'Maintenance' => Icons.build_outlined,
        'Rent' => Icons.home_work_outlined,
        _ => Icons.receipt_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    final total = list.fold(0.0, (s, e) => s + e.amount);
    final mobile = MediaQuery.sizeOf(context).width < 720;

    final byAlloc = <String, double>{};
    for (final e in list) {
      byAlloc[e.allocation] = (byAlloc[e.allocation] ?? 0) + e.amount;
    }

    return ScreenFrame(
      eyebrow: 'Payables',
      title: 'Operating Expenses',
      description: 'Track operating costs, utilities, wages and departmental cost allocations.',
      actionLabel: 'Record expense',
      onAction: _recordExpense,
      child: Column(
        children: [
          ResponsiveKpiGrid(
            mobileColumns: 2,
            desktopColumns: 3,
            cards: [
              KpiCard(label: 'Total expenses', value: Fmt.usd(total), icon: Icons.account_balance_wallet_outlined, color: AppColors.error),
              KpiCard(label: 'Expense entries', value: '${list.length}', icon: Icons.receipt_outlined, color: AppColors.ink),
              KpiCard(
                label: 'Largest allocation',
                value: byAlloc.entries.isEmpty
                    ? '—'
                    : (byAlloc.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key,
                icon: Icons.pie_chart_outline,
                color: AppColors.info,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSearchField(
                    hint: 'Search description, reference, or category',
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['All', 'Electricity', 'Packaging', 'Transport', 'Wages', 'Maintenance', 'Rent'].map((c) {
                        final active = _categoryFilter == c;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(c == 'All' ? 'All Categories' : c, style: TextStyle(fontSize: 11, color: active ? Colors.white : AppColors.ink)),
                            selected: active,
                            backgroundColor: Colors.white,
                            selectedColor: AppColors.primary,
                            side: BorderSide(color: active ? AppColors.primary : AppColors.border),
                            onSelected: (_) => setState(() => _categoryFilter = c),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          if (list.isEmpty)
            const Card(child: EmptyState(icon: Icons.account_balance_wallet_outlined, title: 'No expenses match filters'))
          else if (mobile)
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final e = list[i];
                final allocColor = e.allocation == 'Grocery'
                    ? AppColors.grocery
                    : e.allocation == 'Butchery'
                        ? AppColors.butchery
                        : AppColors.muted;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.backgroundAlt,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(_catIcon(e.category), color: AppColors.ink, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.description, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 2),
                              Text('${e.reference} · ${Fmt.date(e.date)} · ${e.paymentMethod}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                              const SizedBox(height: 6),
                              StatusBadge(e.allocation, color: allocColor),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(Fmt.usd(e.amount), style: AppText.money.copyWith(fontSize: 15, color: AppColors.error)),
                            const SizedBox(height: 4),
                            Text(e.category, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            )
          else
            DataPanel(
              columns: const ['Date', 'Reference', 'Category', 'Description', 'Allocation', 'Payment', 'Amount'],
              rows: list.map((e) => [
                Text(Fmt.date(e.date)),
                Text(e.reference, style: const TextStyle(fontWeight: FontWeight.w600)),
                StatusBadge(e.category, color: AppColors.info),
                Text(e.description),
                StatusBadge(
                  e.allocation,
                  color: e.allocation == 'Grocery'
                      ? AppColors.grocery
                      : (e.allocation == 'Butchery' ? AppColors.butchery : AppColors.muted),
                ),
                Text(e.paymentMethod),
                moneyText(Fmt.usd(e.amount), color: AppColors.error),
              ]).toList(),
            ),
        ],
      ),
    );
  }
}
