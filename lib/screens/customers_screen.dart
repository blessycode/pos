import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../core/api_service.dart';
import '../widgets/shared.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});
  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  String _query = '';
  String _typeFilter = 'All';
  String _statusFilter = 'All';

  List<Customer> get _filtered {
    return DummyData.customers.where((c) {
      if (_typeFilter != 'All' && c.type != _typeFilter.toLowerCase()) return false;
      if (_statusFilter == 'Active' && !c.isActive) return false;
      if (_statusFilter == 'Removed' && c.isActive) return false;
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
      'Add Customer Account',
      ['Full Name', 'Phone Number', 'Email Address', 'Physical Address', 'Customer Type', 'Credit Limit (USD)'],
      dropdownFields: ['Customer Type'],
      dropdownOptions: {'Customer Type': ['Retail', 'Wholesale']},
      saveLabel: 'Save Customer',
    );

    if (result != null && result['Full Name']?.isNotEmpty == true) {
      try {
        await ApiService.instance.createCustomer(
          name: result['Full Name']!,
          phone: result['Phone Number'] ?? '',
          email: result['Email Address'] ?? '',
          address: result['Physical Address'] ?? '',
          creditLimit: double.tryParse(result['Credit Limit (USD)'] ?? '0') ?? 0.0,
        );
        if (mounted) {
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Added customer ${result['Full Name']}'),
            backgroundColor: AppColors.primary,
          ));
        }
      } on ApiException catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error.message), backgroundColor: AppColors.error,
        ));
      }
    }
  }

  void _recordPayment(Customer c) async {
    final amountController = TextEditingController(
      text: c.outstandingBalance > 0 ? c.outstandingBalance.toStringAsFixed(2) : '10.00',
    );
    String method = 'Cash USD';

    await showAppSheetOrDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) {
          final amt = double.tryParse(amountController.text) ?? 0.0;
          final valid = amt > 0 && (c.outstandingBalance == 0 || amt <= c.outstandingBalance);
          final remaining = (c.outstandingBalance - amt).clamp(0.0, double.infinity);

          final body = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Outstanding Balance', style: AppText.bodyMuted),
                    Text(Fmt.usd(c.outstandingBalance), style: AppText.money.copyWith(color: AppColors.error)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text('Payment Amount (USD)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: amountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(isDense: true, prefixText: r'$ '),
                onChanged: (_) => setDState(() {}),
              ),
              const SizedBox(height: 14),
              const Text('Payment Method', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: method,
                items: ['Cash USD', 'EcoCash', 'Bank Transfer', 'Card/Swipe', if (DummyData.exchangeRate != null) 'Cash ZWG']
                    .map((m) => DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(fontSize: 13))))
                    .toList(),
                onChanged: (m) => setDState(() => method = m!),
                decoration: const InputDecoration(isDense: true),
              ),
              if (method == 'Cash ZWG' && DummyData.exchangeRate != null) ...[
                const SizedBox(height: 10),
                Text(
                  'ZWG Due: ${Fmt.zwg(amt * DummyData.exchangeRate!)} (1 USD = ${DummyData.exchangeRate!.toStringAsFixed(2)} ZWG)',
                  style: const TextStyle(fontSize: 12, color: AppColors.muted, fontWeight: FontWeight.w600),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Remaining Balance', style: AppText.bodyMuted),
                  Text(
                    Fmt.usd(remaining),
                    style: AppText.money.copyWith(color: remaining == 0 ? AppColors.success : AppColors.ink),
                  ),
                ],
              ),
            ],
          );

          Future<void> confirm() async {
            if (!valid) return;
            try {
              await ApiService.instance.recordCustomerPayment(
                customerId: c.id, amountUsd: amt, paymentMethod: method,
              );
              if (!mounted || !ctx.mounted) return;
              setState(() {});
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text('Recorded ${Fmt.usd(amt)} payment for ${c.name}'),
                backgroundColor: AppColors.primary,
              ));
            } on ApiException catch (error) {
              if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                content: Text(error.message), backgroundColor: AppColors.error,
              ));
            }
          }

          if (AppBreakpoints.isMobile(ctx)) {
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('Payment · ${c.name}', style: AppText.sectionTitle)),
                          IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Flexible(child: SingleChildScrollView(child: body)),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel'))),
                          const SizedBox(width: 12),
                          Expanded(flex: 2, child: ElevatedButton(onPressed: valid ? confirm : null, child: const Text('Confirm Payment'))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return AlertDialog(
            title: Text('Record Payment · ${c.name}', style: AppText.sectionTitle),
            content: SizedBox(width: 400, child: body),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(onPressed: valid ? confirm : null, child: const Text('Confirm Payment')),
            ],
          );
        },
      ),
    );
  }

  void _openCustomerProfile(Customer c) {
    final utilization = c.creditLimit > 0 ? (c.outstandingBalance / c.creditLimit).clamp(0.0, 1.0) : 0.0;
    showAppSheetOrDialog<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.lightGreenBg,
                  child: Text(c.name.substring(0, 1).toUpperCase(), style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 18)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.name, style: AppText.sectionTitle),
                      Text('${c.phone ?? 'No phone'} · ${c.type.toUpperCase()}', style: AppText.bodyMuted),
                    ],
                  ),
                ),
                StatusBadge(c.isActive ? 'Active' : 'Removed', color: c.isActive ? AppColors.success : AppColors.muted),
              ],
            ),
            const Divider(height: 24),
            Row(
              children: [
                Expanded(child: _MiniStat('Credit Limit', Fmt.usd(c.creditLimit), AppColors.ink)),
                Expanded(child: _MiniStat('Outstanding', Fmt.usd(c.outstandingBalance), c.outstandingBalance > 0 ? AppColors.error : AppColors.success)),
                Expanded(child: _MiniStat('Available', Fmt.usd((c.creditLimit - c.outstandingBalance).clamp(0, double.infinity)), AppColors.primary)),
              ],
            ),
            const SizedBox(height: 14),
            LinearProgressIndicator(
              value: utilization,
              minHeight: 6,
              color: utilization > 0.8 ? AppColors.error : AppColors.primary,
              backgroundColor: AppColors.backgroundAlt,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _recordPayment(c);
              },
              icon: const Icon(Icons.payments_outlined, size: 18),
              label: const Text('Record Account Payment'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    final mobile = MediaQuery.sizeOf(context).width < 720;
    final totalCredit = DummyData.customers.fold(0.0, (s, c) => s + c.outstandingBalance);

    return ScreenFrame(
      eyebrow: 'Directory',
      title: 'Customers & Credit',
      description: 'Customer accounts, credit limits, outstanding balances, and payments.',
      actionLabel: 'Add customer',
      onAction: _addCustomer,
      child: Column(
        children: [
          ResponsiveKpiGrid(
            mobileColumns: 2,
            desktopColumns: 3,
            cards: [
              KpiCard(label: 'Total customers', value: '${DummyData.customers.length}', icon: Icons.people_outline, color: AppColors.ink),
              KpiCard(label: 'Outstanding credit', value: Fmt.usd(totalCredit), icon: Icons.account_balance_outlined, color: AppColors.error),
              KpiCard(label: 'Wholesale accounts', value: '${DummyData.customers.where((c) => c.type == "wholesale").length}', icon: Icons.storefront_outlined, color: AppColors.info),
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
                    hint: 'Search customer name or phone',
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ...['All', 'Retail', 'Wholesale'].map((t) {
                          final active = _typeFilter == t;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(t == 'All' ? 'All Types' : t, style: TextStyle(fontSize: 11, color: active ? Colors.white : AppColors.ink)),
                              selected: active,
                              backgroundColor: Colors.white,
                              selectedColor: AppColors.primary,
                              side: BorderSide(color: active ? AppColors.primary : AppColors.border),
                              onSelected: (_) => setState(() => _typeFilter = t),
                            ),
                          );
                        }),
                        const SizedBox(width: 8),
                        ...['All', 'Active', 'Removed'].map((st) {
                          final active = _statusFilter == st;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(st == 'All' ? 'All Status' : st, style: TextStyle(fontSize: 11, color: active ? Colors.white : AppColors.ink)),
                              selected: active,
                              backgroundColor: Colors.white,
                              selectedColor: AppColors.darkForest,
                              side: BorderSide(color: active ? AppColors.darkForest : AppColors.border),
                              onSelected: (_) => setState(() => _statusFilter = st),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          if (list.isEmpty)
            const Card(child: EmptyState(icon: Icons.people_outline, title: 'No customers match your filters'))
          else if (mobile)
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final c = list[i];
                return Card(
                  child: InkWell(
                    onTap: () => _openCustomerProfile(c),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: AppColors.lightGreenBg,
                            child: Text(c.name.substring(0, 1).toUpperCase(), style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 2),
                                Text('${c.phone ?? '—'} · ${c.type.toUpperCase()}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                                const SizedBox(height: 6),
                                StatusBadge(c.isActive ? 'Active' : 'Removed', color: c.isActive ? AppColors.success : AppColors.muted),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                Fmt.usd(c.outstandingBalance),
                                style: AppText.money.copyWith(
                                  fontSize: 15,
                                  color: c.outstandingBalance > 0 ? AppColors.error : AppColors.success,
                                ),
                              ),
                              Text('Limit ${Fmt.usd(c.creditLimit)}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            )
          else
            DataPanel(
              columns: const ['Customer', 'Phone', 'Email', 'Type', 'Credit Limit', 'Outstanding', 'Status', 'Action'],
              rows: list.map((c) => [
                Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(c.phone ?? '—'),
                Text(c.email ?? '—'),
                StatusBadge(c.type.toUpperCase(), color: c.type == 'wholesale' ? AppColors.info : AppColors.primary),
                moneyText(Fmt.usd(c.creditLimit)),
                moneyText(Fmt.usd(c.outstandingBalance), color: c.outstandingBalance > 0 ? AppColors.error : AppColors.success),
                StatusBadge(c.isActive ? 'Active' : 'Removed', color: c.isActive ? AppColors.success : AppColors.muted),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 10)),
                  onPressed: () => _recordPayment(c),
                  child: const Text('Pay', style: TextStyle(fontSize: 11)),
                ),
              ]).toList(),
            ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.label, this.value, this.color);
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.microLabel),
          const SizedBox(height: 3),
          Text(value, style: AppText.money.copyWith(color: color, fontSize: 15)),
        ],
      );
}
