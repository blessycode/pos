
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
  bool _purchases = true;

  void _receivePurchase() async {
    final result = await showFormDialog(
      context,
      'Receive Supplier Purchase Order',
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
        const SnackBar(content: Text('Received PO and updated warehouse inventory levels atomically'), backgroundColor: AppColors.primary),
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
      saveLabel: 'Dispatch & Receive Transfer',
    );

    if (result != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stock transfer dispatched and received successfully'), backgroundColor: AppColors.primary),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      eyebrow: 'Supply Chain Operations',
      title: 'Purchases & Internal Transfers',
      description: 'Receive vendor stock into the Central Warehouse and transfer inventory between store departments.',
      actionLabel: _purchases ? 'Receive Purchase' : 'New Stock Transfer',
      actionIcon: _purchases ? Icons.local_shipping_outlined : Icons.swap_horiz_rounded,
      onAction: _purchases ? _receivePurchase : _createTransfer,
      tabs: [
        ChoiceChip(
          label: Text(
            'Purchases & Inbound POs',
            style: TextStyle(
              color: _purchases ? Colors.white : AppColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          selected: _purchases,
          backgroundColor: Colors.white,
          selectedColor: AppColors.primary,
          side: BorderSide(color: _purchases ? AppColors.primary : AppColors.border),
          onSelected: (_) => setState(() => _purchases = true),
        ),
        ChoiceChip(
          label: Text(
            'Internal Stock Transfers',
            style: TextStyle(
              color: !_purchases ? Colors.white : AppColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          selected: !_purchases,
          backgroundColor: Colors.white,
          selectedColor: AppColors.primary,
          side: BorderSide(color: !_purchases ? AppColors.primary : AppColors.border),
          onSelected: (_) => setState(() => _purchases = false),
        ),
      ],
      child: _purchases ? _buildPurchasesTable() : _buildTransfersTable(),
    );
  }

  Widget _buildPurchasesTable() {
    return Column(
      children: [
        SummaryRow(items: [
          ('TOTAL PURCHASES LOGGED', '${DummyData.purchases.length}', AppColors.ink),
          ('TOTAL PROCUREMENT VALUE', Fmt.usd(DummyData.purchases.fold(0.0, (s, p) => s + p.total)), AppColors.primary),
        ]),
        const SizedBox(height: 16),
        DataPanel(
          columns: const ['PO #', 'Supplier', 'Destination', 'Items', 'Total Value', 'Date Received', 'Status'],
          rows: DummyData.purchases.map((p) => [
            Text(p.poNumber, style: const TextStyle(fontWeight: FontWeight.w900)),
            Text(p.supplierName),
            Text(p.destination),
            Text('${p.itemCount} items'),
            moneyText(Fmt.usd(p.total)),
            Text(p.receivedDate),
            StatusPill(p.status, color: AppColors.primary),
          ]).toList(),
        ),
      ],
    );
  }

  Widget _buildTransfersTable() {
    return Column(
      children: [
        SummaryRow(items: [
          ('TRANSFERS LOGGED', '${DummyData.transfers.length}', AppColors.ink),
          ('COMPLETED TRANSIT', '${DummyData.transfers.where((t) => t.status == "Received").length}', AppColors.primary),
        ]),
        const SizedBox(height: 16),
        DataPanel(
          columns: const ['Transfer #', 'Source Location', 'Destination', 'Items', 'Created / Dispatched', 'Status'],
          rows: DummyData.transfers.map((t) => [
            Text(t.transferNumber, style: const TextStyle(fontWeight: FontWeight.w900)),
            Text(t.source),
            Text(t.destination),
            Text('${t.itemCount} lines'),
            Text(t.createdDate),
            StatusPill(t.status, color: t.status == 'Received' ? AppColors.primary : AppColors.warning),
          ]).toList(),
        ),
      ],
    );
  }
}
