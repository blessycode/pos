import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../widgets/shared.dart';

class OperationsScreen extends StatefulWidget {
  const OperationsScreen({super.key});
  @override
  State<OperationsScreen> createState() => _OperationsScreenState();
}

class _OperationsScreenState extends State<OperationsScreen> {
  int _tab = 0;

  void _receivePurchase() async {
    final result = await showFormDialog(
      context,
      'Receive Supplier Purchase',
      ['Supplier', 'Destination Location', 'Total Order Value (USD)', 'Item Count', 'Notes'],
      dropdownFields: ['Supplier', 'Destination Location'],
      dropdownOptions: {
        'Supplier': DummyData.suppliers.map((s) => s.name).toList(),
        'Destination Location': ['Central Warehouse', 'Grocery Shop', 'Butchery Cold Room'],
      },
      saveLabel: 'Receive PO & Stock In',
    );

    if (result != null && result['Supplier']?.isNotEmpty == true) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Received PO and updated warehouse inventory levels'),
          backgroundColor: AppColors.primary,
        ),
      );
    }
  }

  void _createTransfer() async {
    final result = await showFormDialog(
      context,
      'Internal Stock Transfer',
      ['Source Location', 'Destination Location', 'Product', 'Quantity'],
      dropdownFields: ['Source Location', 'Destination Location', 'Product'],
      dropdownOptions: {
        'Source Location': ['Central Warehouse', 'Grocery Shop', 'Butchery'],
        'Destination Location': ['Grocery Shop', 'Butchery', 'Central Warehouse'],
        'Product': DummyData.products.where((p) => p.isActive).map((p) => p.name).toList(),
      },
      saveLabel: 'Dispatch & Receive',
    );

    if (result != null) {
      if (!mounted) return;
      if (result['Source Location'] == result['Destination Location']) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Source and destination must differ'), backgroundColor: AppColors.error),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Stock transfer dispatched and received'),
          backgroundColor: AppColors.primary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final purchases = _tab == 0;
    final mobile = MediaQuery.sizeOf(context).width < 720;

    return ScreenFrame(
      eyebrow: 'Supply Chain',
      title: 'Purchases & Transfers',
      description: 'Receive supplier purchases into warehouse and transfer stock between locations.',
      actionLabel: purchases ? 'Receive Purchase' : 'New Transfer',
      actionIcon: purchases ? Icons.local_shipping_outlined : Icons.swap_horiz_rounded,
      onAction: purchases ? _receivePurchase : _createTransfer,
      child: Column(
        children: [
          SegmentedTabBar(
            tabs: const ['Purchases', 'Internal Transfers'],
            selectedIndex: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: AppSpacing.md),
          if (purchases) ...[
            SummaryRow(items: [
              ('PURCHASE ORDERS', '${DummyData.purchases.length}', AppColors.ink),
              ('PROCUREMENT VALUE', Fmt.usd(DummyData.purchases.fold(0.0, (s, p) => s + p.total)), AppColors.primary),
            ]),
            const SizedBox(height: AppSpacing.md),
            if (mobile)
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: DummyData.purchases.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final p = DummyData.purchases[i];
                  return Card(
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
                                Text('${p.poNumber} · ${p.supplierName}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 2),
                                Text('${p.destination} · ${p.itemCount} items · ${p.receivedDate}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(Fmt.usd(p.total), style: AppText.money.copyWith(fontSize: 15)),
                              const SizedBox(height: 6),
                              StatusBadge(p.status, color: AppColors.success),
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
                columns: const ['PO #', 'Supplier', 'Destination', 'Items', 'Total Value', 'Received', 'Status'],
                rows: DummyData.purchases.map((p) => [
                  Text(p.poNumber, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(p.supplierName),
                  Text(p.destination),
                  Text('${p.itemCount} items'),
                  moneyText(Fmt.usd(p.total)),
                  Text(p.receivedDate),
                  StatusBadge(p.status, color: AppColors.success),
                ]).toList(),
              ),
          ] else ...[
            SummaryRow(items: [
              ('TRANSFERS LOGGED', '${DummyData.transfers.length}', AppColors.ink),
              ('COMPLETED', '${DummyData.transfers.where((t) => t.status == "Received").length}', AppColors.success),
            ]),
            const SizedBox(height: AppSpacing.md),
            if (mobile)
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: DummyData.transfers.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final t = DummyData.transfers[i];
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
                            child: const Icon(Icons.swap_horiz_rounded, color: AppColors.info, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${t.transferNumber} · ${t.source} → ${t.destination}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 2),
                                Text('${t.itemCount} lines · ${t.createdDate}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                              ],
                            ),
                          ),
                          StatusBadge(t.status, color: t.status == 'Received' ? AppColors.success : AppColors.warning),
                        ],
                      ),
                    ),
                  );
                },
              )
            else
              DataPanel(
                columns: const ['Transfer #', 'Source', 'Destination', 'Items', 'Created', 'Status'],
                rows: DummyData.transfers.map((t) => [
                  Text(t.transferNumber, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(t.source),
                  Text(t.destination),
                  Text('${t.itemCount} lines'),
                  Text(t.createdDate),
                  StatusBadge(t.status, color: t.status == 'Received' ? AppColors.success : AppColors.warning),
                ]).toList(),
              ),
          ],
        ],
      ),
    );
  }
}
