import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../core/api_service.dart';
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
        (s.contactPerson?.toLowerCase().contains(q) ?? false)).toList();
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
      try {
        await ApiService.instance.createSupplier(
          name: name,
          contactPerson: result['Contact Person'] ?? '',
          phone: result['Phone'] ?? '',
          email: result['Email'] ?? '',
          address: result['Address'] ?? '',
          openingBalance: double.tryParse(result['Opening Balance Owed'] ?? '0') ?? 0,
        );
        if (!mounted) return;
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added supplier $name'), backgroundColor: AppColors.primary),
        );
      } on ApiException catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message), backgroundColor: AppColors.error),
        );
      }
    }
  }

  void _paySupplier(Supplier s) async {
    final controller = TextEditingController(
      text: s.balanceOwed > 0 ? s.balanceOwed.toStringAsFixed(2) : '100.00',
    );

    await showAppSheetOrDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) {
          final amt = double.tryParse(controller.text) ?? 0.0;
          final valid = amt > 0 && (s.balanceOwed == 0 || amt <= s.balanceOwed);
          final remaining = (s.balanceOwed - amt).clamp(0.0, double.infinity);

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
                    const Text('Balance Owed', style: AppText.bodyMuted),
                    Text(Fmt.usd(s.balanceOwed), style: AppText.money.copyWith(color: AppColors.error)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text('Payment Amount (USD)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(isDense: true, prefixText: r'$ '),
                onChanged: (_) => setDState(() {}),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Remaining Balance', style: AppText.bodyMuted),
                  Text(
                    Fmt.usd(remaining),
                    style: AppText.money.copyWith(color: remaining == 0 ? AppColors.success : AppColors.warning),
                  ),
                ],
              ),
            ],
          );

          Future<void> submit() async {
            if (!valid) return;
            try {
              await ApiService.instance.updateSupplierBalance(s, remaining);
            } on ApiException catch (error) {
              if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(content: Text(error.message), backgroundColor: AppColors.error),
              );
              return;
            }
            if (!mounted || !ctx.mounted) return;
            setState(() {});
            Navigator.pop(ctx);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Paid ${Fmt.usd(amt)} to ${s.name}'), backgroundColor: AppColors.primary),
            );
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
                          Expanded(child: Text('Pay · ${s.name}', style: AppText.sectionTitle)),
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
                          Expanded(flex: 2, child: ElevatedButton(onPressed: valid ? submit : null, child: const Text('Record Payment'))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return AlertDialog(
            title: Text('Pay Supplier · ${s.name}', style: AppText.sectionTitle),
            content: SizedBox(width: 380, child: body),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(onPressed: valid ? submit : null, child: const Text('Record Payment')),
            ],
          );
        },
      ),
    );
  }

  void _openSupplierDetails(Supplier s) {
    final pos = DummyData.purchases.where((p) => p.supplierName == s.name).toList();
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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.name, style: AppText.sectionTitle),
                      Text('${s.code} · Contact: ${s.contactPerson ?? '—'}', style: AppText.bodyMuted),
                    ],
                  ),
                ),
                StatusBadge(s.balanceOwed > 0 ? 'Balance Due' : 'Settled', color: s.balanceOwed > 0 ? AppColors.warning : AppColors.success),
              ],
            ),
            const Divider(height: 22),
            Text('Phone: ${s.phone ?? '—'}', style: AppText.body),
            Text('Email: ${s.email ?? '—'}', style: AppText.body),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Accounts Payable Balance', style: AppText.bodyMuted),
                Text(Fmt.usd(s.balanceOwed), style: AppText.cardValue.copyWith(color: s.balanceOwed > 0 ? AppColors.error : AppColors.success, fontSize: 18)),
              ],
            ),
            if (pos.isNotEmpty) ...[
              const Divider(height: 22),
              const Text('Recent Purchase Orders', style: AppText.microLabel),
              const SizedBox(height: 6),
              ...pos.map((po) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${po.poNumber} · ${po.receivedDate}', style: const TextStyle(fontSize: 13)),
                        Text(Fmt.usd(po.total), style: AppText.money),
                      ],
                    ),
                  )),
            ],
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _paySupplier(s);
              },
              icon: const Icon(Icons.payments_outlined, size: 18),
              label: const Text('Pay Supplier'),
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
    final totalPayable = DummyData.suppliers.fold(0.0, (s, sup) => s + sup.balanceOwed);

    return ScreenFrame(
      eyebrow: 'Directory',
      title: 'Suppliers',
      description: 'Vendor contacts, accounts payable balances, and payment settlements.',
      actionLabel: 'Add supplier',
      onAction: _addSupplier,
      child: Column(
        children: [
          ResponsiveKpiGrid(
            mobileColumns: 2,
            desktopColumns: 2,
            cards: [
              KpiCard(label: 'Active suppliers', value: '${DummyData.suppliers.length}', icon: Icons.local_shipping_outlined, color: AppColors.ink),
              KpiCard(label: 'Accounts payable', value: Fmt.usd(totalPayable), icon: Icons.account_balance_wallet_outlined, color: AppColors.error),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: AppSearchField(
                hint: 'Search supplier or contact person',
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          if (list.isEmpty)
            const Card(child: EmptyState(icon: Icons.local_shipping_outlined, title: 'No suppliers found'))
          else if (mobile)
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final s = list[i];
                return Card(
                  child: InkWell(
                    onTap: () => _openSupplierDetails(s),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.lightGreenBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.local_shipping_outlined, color: AppColors.primary, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 2),
                                Text('${s.contactPerson ?? '—'} · ${s.phone ?? '—'}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                                const SizedBox(height: 4),
                                Text(s.code, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                Fmt.usd(s.balanceOwed),
                                style: AppText.money.copyWith(
                                  fontSize: 15,
                                  color: s.balanceOwed > 0 ? AppColors.warning : AppColors.success,
                                ),
                              ),
                              const SizedBox(height: 6),
                              StatusBadge(
                                s.balanceOwed > 0 ? 'Pending' : 'Settled',
                                color: s.balanceOwed > 0 ? AppColors.warning : AppColors.success,
                              ),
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
              columns: const ['Supplier', 'Code', 'Contact', 'Phone', 'Email', 'Balance Owed', 'Status', 'Action'],
              rows: list.map((s) => [
                Text(s.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(s.code, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                Text(s.contactPerson ?? '—'),
                Text(s.phone ?? '—'),
                Text(s.email ?? '—'),
                moneyText(Fmt.usd(s.balanceOwed), color: s.balanceOwed > 0 ? AppColors.warning : AppColors.success),
                StatusBadge(s.balanceOwed > 0 ? 'Pending' : 'Settled', color: s.balanceOwed > 0 ? AppColors.warning : AppColors.success),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 10)),
                  onPressed: () => _paySupplier(s),
                  child: const Text('Pay', style: TextStyle(fontSize: 11)),
                ),
              ]).toList(),
            ),
        ],
      ),
    );
  }
}
