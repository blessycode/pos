
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../widgets/shared.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});
  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  String _query = '';
  String _typeFilter = 'All';

  List<Customer> get _filtered {
    return DummyData.customers.where((c) {
      if (_typeFilter != 'All' && c.type != _typeFilter.toLowerCase()) return false;
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        return c.name.toLowerCase().contains(q) || (c.phone?.toLowerCase().contains(q) ?? false);
      }
      return true;
    }).toList();
  }

  void _addCustomer() async {
    final result = await showFormDialog(
      context,
      'Add New Customer Account',
      ['Full Name', 'Phone Number', 'Email Address', 'Physical Address', 'Customer Type', 'Credit Limit (USD)'],
      dropdownFields: ['Customer Type'],
      dropdownOptions: {'Customer Type': ['Retail', 'Wholesale']},
      saveLabel: 'Save Customer',
    );

    if (result != null && result['Full Name']?.isNotEmpty == true) {
      final newCust = Customer(
        id: 'cust-${DateTime.now().millisecondsSinceEpoch}',
        name: result['Full Name']!,
        phone: result['Phone Number'],
        email: result['Email Address'],
        address: result['Physical Address'],
        type: (result['Customer Type'] ?? 'Retail').toLowerCase(),
        creditLimit: double.tryParse(result['Credit Limit (USD)'] ?? '0') ?? 0.0,
        outstandingBalance: 0.0,
      );
      setState(() => DummyData.customers.add(newCust));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added customer ${newCust.name}'), backgroundColor: AppColors.primary),
        );
      }
    }
  }

  void _recordPayment(Customer c) async {
    final amountController = TextEditingController(text: c.outstandingBalance > 0 ? c.outstandingBalance.toStringAsFixed(2) : '10.00');
    String method = 'Cash USD';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) {
          final amt = double.tryParse(amountController.text) ?? 0.0;
          final remaining = (c.outstandingBalance - amt).clamp(0.0, double.infinity);

          return AlertDialog(
            title: Text('Record Payment — ${c.name}', style: const TextStyle(fontWeight: FontWeight.w900)),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Current Outstanding Balance: ${Fmt.usd(c.outstandingBalance)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 14),
                  const Text('Payment Amount (USD)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(isDense: true, prefixText: r'$ '),
                    onChanged: (_) => setDState(() {}),
                  ),
                  const SizedBox(height: 14),
                  const Text('Payment Method', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: method,
                    items: ['Cash USD', 'EcoCash', 'Bank Transfer', 'Card/Swipe', if (DummyData.exchangeRate != null) 'Cash ZWG']
                        .map((m) => DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(fontSize: 12))))
                        .toList(),
                    onChanged: (m) => setDState(() => method = m!),
                    decoration: const InputDecoration(isDense: true),
                  ),
                  if (method == 'Cash ZWG' && DummyData.exchangeRate != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      'ZWG Due: ${Fmt.zwg(amt * DummyData.exchangeRate!)} (@ 1 USD = ${DummyData.exchangeRate!.toStringAsFixed(2)} ZWG)',
                      style: const TextStyle(fontSize: 11, color: AppColors.muted, fontWeight: FontWeight.w700),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Text('Remaining Balance: ${Fmt.usd(remaining)}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: remaining == 0 ? AppColors.primary : AppColors.ink)),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: amt > 0 ? () {
                  setState(() {
                    final idx = DummyData.customers.indexWhere((x) => x.id == c.id);
                    if (idx != -1) {
                      DummyData.customers[idx] = Customer(
                        id: c.id,
                        name: c.name,
                        phone: c.phone,
                        email: c.email,
                        address: c.address,
                        type: c.type,
                        creditLimit: c.creditLimit,
                        outstandingBalance: remaining,
                        isActive: c.isActive,
                      );
                    }
                  });
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Recorded payment of ${Fmt.usd(amt)} for ${c.name}'), backgroundColor: AppColors.primary),
                  );
                } : null,
                child: const Text('Confirm Payment'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;

    return ScreenFrame(
      eyebrow: 'Directory',
      title: 'Customers & Credit Accounts',
      description: 'Customer directory, store credit balances, payment receipts, and credit limit compliance.',
      actionLabel: 'Add customer',
      onAction: _addCustomer,
      child: Column(
        children: [
          SummaryRow(items: [
            ('TOTAL REGISTERED CUSTOMERS', '${DummyData.customers.length}', AppColors.ink),
            ('TOTAL OUTSTANDING BALANCE', Fmt.usd(DummyData.customers.fold(0.0, (s, c) => s + c.outstandingBalance)), AppColors.error),
            ('WHOLESALE ACCOUNTS', '${DummyData.customers.where((c) => c.type == "wholesale").length}', const Color(0xFF6366F1)),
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
                        hintText: 'Search customer name or phone',
                      ),
                    ),
                  ),
                  DropdownButton<String>(
                    value: _typeFilter,
                    underline: const SizedBox(),
                    items: ['All', 'Retail', 'Wholesale'].map((t) => DropdownMenuItem(value: t, child: Text(t == 'All' ? 'All Account Types' : t, style: const TextStyle(fontSize: 12)))).toList(),
                    onChanged: (v) => setState(() => _typeFilter = v!),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          DataPanel(
            columns: const ['Customer', 'Phone', 'Email', 'Type', 'Credit Limit', 'Outstanding', 'Status', 'Payment Action'],
            rows: list.map((c) => [
              Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800)),
              Text(c.phone ?? '—'),
              Text(c.email ?? '—'),
              StatusPill(c.type.toUpperCase(), color: c.type == 'wholesale' ? const Color(0xFF6366F1) : AppColors.primary),
              moneyText(Fmt.usd(c.creditLimit)),
              Text(Fmt.usd(c.outstandingBalance), style: TextStyle(fontWeight: FontWeight.w900, color: c.outstandingBalance > 0 ? AppColors.error : AppColors.primary)),
              StatusPill(c.isActive ? 'Active' : 'Removed', color: c.isActive ? AppColors.primary : Colors.grey),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.outstandingBalance > 0 ? AppColors.primary : AppColors.background,
                  foregroundColor: c.outstandingBalance > 0 ? Colors.white : AppColors.muted,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                onPressed: () => _recordPayment(c),
                icon: const Icon(Icons.payment, size: 14),
                label: const Text('Pay', style: TextStyle(fontSize: 10)),
              ),
            ]).toList(),
          ),
        ],
      ),
    );
  }
}
