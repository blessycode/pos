
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../widgets/shared.dart';

class TillsScreen extends StatefulWidget {
  const TillsScreen({super.key});
  @override
  State<TillsScreen> createState() => _TillsScreenState();
}

class _TillsScreenState extends State<TillsScreen> {
  int _tab = 0;

  void _openShift() async {
    final result = await showFormDialog(
      context,
      'Open Till Register Shift',
      ['Till Register', 'Assigned Cashier', 'Opening Float (USD)'],
      dropdownFields: ['Till Register', 'Assigned Cashier'],
      dropdownOptions: {
        'Till Register': ['TILL-01 (Grocery)', 'TILL-02 (Butchery)'],
        'Assigned Cashier': DummyData.cashiers.map((c) => c.name).toList(),
      },
      initial: {'Opening Float (USD)': '100.00'},
      saveLabel: 'Open Shift',
    );

    if (result != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Shift opened on ${result['Till Register']} for ${result['Assigned Cashier']}'), backgroundColor: AppColors.primary),
      );
    }
  }

  void _closeShift(CashSession s) async {
    final countedController = TextEditingController(text: s.expectedCash.toStringAsFixed(2));

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) {
          final counted = double.tryParse(countedController.text) ?? 0.0;
          final variance = counted - s.expectedCash;

          return AlertDialog(
            title: Text('Close & Reconcile Shift — ${s.tillNumber}', style: const TextStyle(fontWeight: FontWeight.w900)),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Operator: ${s.operatorName ?? "Cashier"}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text('Opening Float: ${Fmt.usd(s.openingFloat)}'),
                  Text('Cash Sales: ${Fmt.usd(s.cashSales)}'),
                  const Divider(height: 18),
                  Text('Server Expected Cash in Drawer: ${Fmt.usd(s.expectedCash)}', style: const TextStyle(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 14),
                  const Text('Actual Cash Counted in Drawer (USD)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: countedController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(isDense: true, prefixText: r'$ '),
                    onChanged: (_) => setDState(() {}),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Variance:', style: TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        variance == 0 ? r'$0.00 (Balanced)' : (variance > 0 ? '+${Fmt.usd(variance)} (Overage)' : '-${Fmt.usd(variance.abs())} (Shortage)'),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: variance == 0 ? AppColors.primary : (variance > 0 ? AppColors.info : AppColors.error),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Closed ${s.tillNumber} with variance ${Fmt.usd(variance)}'), backgroundColor: AppColors.primary),
                  );
                },
                child: const Text('Reconcile & Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _addCashier() async {
    final result = await showFormDialog(
      context,
      'Add Cashier Operator',
      ['Full Name', 'Phone Number', 'Department', 'Operator ID', 'Login Username', 'Initial Password', 'POS PIN (4-8 digits)'],
      dropdownFields: ['Department'],
      dropdownOptions: {'Department': ['Grocery', 'Butchery']},
      saveLabel: 'Create Cashier Account',
    );

    if (result != null && result['Full Name']?.isNotEmpty == true) {
      final newOp = CashierOperator(
        id: 'c-${DateTime.now().millisecondsSinceEpoch}',
        code: result['Operator ID']?.isNotEmpty == true ? result['Operator ID']! : 'CASH-00${DummyData.cashiers.length + 1}',
        name: result['Full Name']!,
        phone: result['Phone Number'] ?? '+263 77 000 0000',
        department: result['Department'] ?? 'Grocery',
      );
      setState(() => DummyData.cashiers.add(newOp));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Created cashier ${newOp.name} (${newOp.code})'), backgroundColor: AppColors.primary),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const tabs = ['Till Registers', 'Cashier Operators', 'Shift Reconciliations'];

    return ScreenFrame(
      eyebrow: 'Cash & Till Management',
      title: 'Tills, Cashiers & Shifts',
      description: 'Manage registers, cashier assignments, opening floats, and end-of-day drawer cash reconciliations.',
      actionLabel: _tab == 1 ? 'Add Cashier' : 'Open Shift',
      actionIcon: _tab == 1 ? Icons.person_add_alt_1_rounded : Icons.lock_open_rounded,
      onAction: _tab == 1 ? _addCashier : _openShift,
      tabs: List.generate(3, (i) {
        final selected = _tab == i;
        return ChoiceChip(
          label: Text(
            tabs[i],
            style: TextStyle(
              color: selected ? Colors.white : AppColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          selected: selected,
          backgroundColor: Colors.white,
          selectedColor: AppColors.primary,
          side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
          onSelected: (_) => setState(() => _tab = i),
        );
      }),
      child: switch (_tab) {
        0 => _buildRegistersTab(),
        1 => _buildCashiersTab(),
        _ => _buildReconciliationsTab(),
      },
    );
  }

  Widget _buildRegistersTab() => DataPanel(
    columns: const ['Till', 'Department', 'Location', 'Assigned Operator', 'Opened At', 'Opening Float', 'Net Cash Sales', 'Expected Cash', 'Status', 'Action'],
    rows: DummyData.cashSessions.map((s) => [
      Text(s.tillNumber, style: const TextStyle(fontWeight: FontWeight.w900)),
      StatusPill(s.department == 'GROCERY' ? 'Grocery' : 'Butchery', color: s.department == 'GROCERY' ? AppColors.grocery : AppColors.butchery),
      Text(s.locationName),
      Text(s.operatorName ?? '—', style: const TextStyle(fontWeight: FontWeight.w700)),
      Text(Fmt.time(s.openedAt)),
      moneyText(Fmt.usd(s.openingFloat)),
      moneyText(Fmt.usd(s.cashSales)),
      moneyText(Fmt.usd(s.expectedCash)),
      StatusPill(s.status, color: s.isOpen ? AppColors.primary : Colors.grey),
      ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.error,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        ),
        onPressed: () => _closeShift(s),
        child: const Text('Close Shift', style: TextStyle(fontSize: 10)),
      ),
    ]).toList(),
  );

  Widget _buildCashiersTab() => DataPanel(
    columns: const ['Operator Code', 'Name', 'Phone', 'Department', 'Current Assignment', 'Total Shifts', 'Duty Status', 'Action'],
    rows: DummyData.cashiers.map((c) => [
      Text(c.code, style: const TextStyle(fontWeight: FontWeight.w900)),
      Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800)),
      Text(c.phone),
      Text(c.department),
      Text(c.currentAssignment ?? 'Unassigned'),
      Text('${c.totalShifts}'),
      StatusPill(c.onDuty ? 'On Duty' : 'Off Duty', color: c.onDuty ? AppColors.primary : Colors.grey),
      ElevatedButton(
        style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
        onPressed: _openShift,
        child: const Text('Assign Till', style: TextStyle(fontSize: 10)),
      ),
    ]).toList(),
  );

  Widget _buildReconciliationsTab() => DataPanel(
    columns: const ['Shift #', 'Till', 'Department', 'Cashier', 'Opened At', 'Closed At', 'Opening Float', 'Cash Sales', 'Expected', 'Actual', 'Variance', 'Status'],
    rows: [
      [const Text('SH-0104'), const Text('TILL-01'), const Text('Grocery'), const Text('Blessed Zhou'), const Text('23 Nov · 08:01'), const Text('18:04'), moneyText(r'$100.00'), moneyText(r'$1,740.20'), moneyText(r'$1,840.20'), moneyText(r'$1,840.20'), moneyText(r'$0.00'), const StatusPill('Reconciled')],
      [const Text('SH-0103'), const Text('TILL-02'), const Text('Butchery'), const Text('Tariro Ncube'), const Text('23 Nov · 08:09'), const Text('18:12'), moneyText(r'$100.00'), moneyText(r'$1,104.50'), moneyText(r'$1,204.50'), moneyText(r'$1,199.50'), Text(r'-$5.00', style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w900)), const StatusPill('Shortage', color: AppColors.error)],
    ],
  );
}
