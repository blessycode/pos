
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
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
      final newExp = Expense(
        id: 'e-${DateTime.now().millisecondsSinceEpoch}',
        reference: result['Reference Code']?.isNotEmpty == true ? result['Reference Code']! : 'EXP-00${85 + DummyData.expenses.length}',
        category: result['Category'] ?? 'Electricity',
        description: result['Description'] ?? 'Business operational cost',
        allocation: result['Allocation'] ?? 'Business-Wide',
        paymentMethod: result['Payment Method'] ?? 'Cash USD',
        amount: double.tryParse(result['Amount (USD)'] ?? '0') ?? 0.0,
        date: DateTime.now(),
      );

      setState(() => DummyData.expenses.insert(0, newExp));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Recorded expense ${newExp.reference}'), backgroundColor: AppColors.primary),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    final total = list.fold(0.0, (s, e) => s + e.amount);

    return ScreenFrame(
      eyebrow: 'Payables & Overheads',
      title: 'Operating Expenses',
      description: 'Track operational costs, utilities, packaging, and department-specific cost allocations.',
      actionLabel: 'Record expense',
      onAction: _recordExpense,
      child: Column(
        children: [
          SummaryRow(items: [
            ('TOTAL EXPENSES (FILTERED)', Fmt.usd(total), AppColors.error),
            ('EXPENSE COUNT', '${list.length}', AppColors.ink),
          ]),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 280,
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: const InputDecoration(
                        isDense: true,
                        prefixIcon: Icon(Icons.search, size: 20),
                        hintText: 'Search description, reference, category',
                      ),
                    ),
                  ),
                  DropdownButton<String>(
                    value: _categoryFilter,
                    underline: const SizedBox(),
                    items: ['All', 'Electricity', 'Packaging', 'Transport', 'Wages', 'Maintenance', 'Rent'].map((c) => DropdownMenuItem(value: c, child: Text(c == 'All' ? 'All Categories' : c, style: const TextStyle(fontSize: 12)))).toList(),
                    onChanged: (v) => setState(() => _categoryFilter = v!),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          DataPanel(
            columns: const ['Date', 'Reference', 'Category', 'Description', 'Allocation', 'Payment Method', 'Amount'],
            rows: list.map((e) => [
              Text(Fmt.date(e.date)),
              Text(e.reference, style: const TextStyle(fontWeight: FontWeight.w800)),
              StatusPill(e.category, color: const Color(0xFF6366F1)),
              Text(e.description),
              StatusPill(e.allocation, color: e.allocation == 'Grocery' ? AppColors.grocery : (e.allocation == 'Butchery' ? AppColors.butchery : AppColors.muted)),
              Text(e.paymentMethod),
              moneyText(Fmt.usd(e.amount)),
            ]).toList(),
          ),
        ],
      ),
    );
  }
}
