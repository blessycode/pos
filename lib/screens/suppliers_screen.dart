
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../widgets/shared.dart';

class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({super.key});
  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  String _query = '';

  List<Supplier> get _filtered {
    if (_query.isEmpty) return DummyData.suppliers;
    final q = _query.toLowerCase();
    return DummyData.suppliers.where((s) =>
      s.name.toLowerCase().contains(q) ||
      (s.contactPerson?.toLowerCase().contains(q) ?? false)
    ).toList();
  }

  void _addSupplier() async {
    final result = await showFormDialog(
      context,
      'Add Supplier Partner',
      ['Business Name', 'Contact Person', 'Phone', 'Email', 'Address', 'Opening Balance Owed'],
      saveLabel: 'Save Supplier',
    );

    if (result != null && result['Business Name']?.isNotEmpty == true) {
      final name = result['Business Name']!;
      final code = 'SUP-${name.toUpperCase().replaceAll(' ', '-')}-01';
      final newSup = Supplier(
        id: 's-${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        contactPerson: result['Contact Person'],
        phone: result['Phone'],
        email: result['Email'],
        address: result['Address'],
        balanceOwed: double.tryParse(result['Opening Balance Owed'] ?? '0') ?? 0.0,
        code: code,
      );
      setState(() => DummyData.suppliers.add(newSup));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added supplier $name'), backgroundColor: AppColors.primary),
        );
      }
    }
  }

  void _paySupplier(Supplier s) async {
    final controller = TextEditingController(text: s.balanceOwed > 0 ? s.balanceOwed.toStringAsFixed(2) : '100.00');

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) {
          final amt = double.tryParse(controller.text) ?? 0.0;
          final remaining = (s.balanceOwed - amt).clamp(0.0, double.infinity);

          return AlertDialog(
            title: Text('Pay Supplier — ${s.name}', style: const TextStyle(fontWeight: FontWeight.w900)),
            content: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Current Balance Owed: ${Fmt.usd(s.balanceOwed)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  const Text('Payment Amount (USD)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(isDense: true, prefixText: r'$ '),
                    onChanged: (_) => setDState(() {}),
                  ),
                  const SizedBox(height: 12),
                  Text('Remaining Balance Owed: ${Fmt.usd(remaining)}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: remaining == 0 ? AppColors.primary : AppColors.warning)),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: amt > 0 ? () {
                  setState(() {
                    final idx = DummyData.suppliers.indexWhere((x) => x.id == s.id);
                    if (idx != -1) {
                      DummyData.suppliers[idx] = Supplier(
                        id: s.id,
                        name: s.name,
                        contactPerson: s.contactPerson,
                        phone: s.phone,
                        email: s.email,
                        address: s.address,
                        balanceOwed: remaining,
                        code: s.code,
                        isActive: s.isActive,
                      );
                    }
                  });
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Paid ${Fmt.usd(amt)} to ${s.name}'), backgroundColor: AppColors.primary),
                  );
                } : null,
                child: const Text('Record Payment'),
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
      title: 'Suppliers Directory',
      description: 'Vendor profiles, contact persons, accounts payable, and procurement invoices.',
      actionLabel: 'Add supplier',
      onAction: _addSupplier,
      child: Column(
        children: [
          SummaryRow(items: [
            ('TOTAL ACTIVE SUPPLIERS', '${DummyData.suppliers.length}', AppColors.ink),
            ('TOTAL ACCOUNTS PAYABLE', Fmt.usd(DummyData.suppliers.fold(0.0, (s, sup) => s + sup.balanceOwed)), AppColors.error),
          ]),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: 320,
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(Icons.search, size: 20),
                    hintText: 'Search supplier or contact person',
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          DataPanel(
            columns: const ['Supplier Name', 'Code', 'Contact Person', 'Phone', 'Email', 'Balance Owed', 'Status', 'Payment'],
            rows: list.map((s) => [
              Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800)),
              Text(s.code, style: const TextStyle(fontSize: 10, color: AppColors.muted)),
              Text(s.contactPerson ?? '—'),
              Text(s.phone ?? '—'),
              Text(s.email ?? '—'),
              Text(Fmt.usd(s.balanceOwed), style: TextStyle(fontWeight: FontWeight.w900, color: s.balanceOwed > 0 ? AppColors.warning : AppColors.primary)),
              StatusPill(s.balanceOwed > 0 ? 'Pending' : 'Settled', color: s.balanceOwed > 0 ? AppColors.warning : AppColors.primary),
              ElevatedButton(
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                onPressed: () => _paySupplier(s),
                child: const Text('Pay Vendor', style: TextStyle(fontSize: 10)),
              ),
            ]).toList(),
          ),
        ],
      ),
    );
  }
}
