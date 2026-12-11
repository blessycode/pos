import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../core/file_export_service.dart';
import '../core/api_service.dart';
import '../widgets/shared.dart';
import 'receipt_screen.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});
  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  String _query = '';
  String _departmentFilter = 'All';
  String _statusFilter = 'All';

  List<Sale> get _filtered {
    return DummyData.sales.where((s) {
      if (_departmentFilter != 'All' && s.department != _departmentFilter) return false;
      if (_statusFilter != 'All' && s.status != _statusFilter.toLowerCase()) return false;
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        return s.receiptNumber.toLowerCase().contains(q) ||
            s.customerName.toLowerCase().contains(q) ||
            s.cashierName.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }

  void _viewReceipt(Sale sale) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ReceiptScreen(sale: sale, onNewSale: () => Navigator.pop(context))),
    );
  }

  Future<void> _voidSale(Sale sale) async {
    final reasonController = TextEditingController();
    var submitting = false;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Void receipt?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${sale.receiptNumber} will be marked void and its stock will be returned. This action is recorded in the audit trail.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: reasonController,
                enabled: !submitting,
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Reason for voiding *',
                  hintText: 'Example: Wrong items captured',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: submitting
                  ? null
                  : () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: submitting
                  ? null
                  : () async {
                      final reason = reasonController.text.trim();
                      if (reason.length < 3) {
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          const SnackBar(content: Text('Enter a clear reason for voiding.')),
                        );
                        return;
                      }
                      setDialogState(() => submitting = true);
                      try {
                        await ApiService.instance.voidSale(
                          saleId: sale.id,
                          reason: reason,
                        );
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } on ApiException catch (error) {
                        if (dialogContext.mounted) {
                          setDialogState(() => submitting = false);
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(
                              content: Text(error.message),
                              backgroundColor: AppColors.error,
                            ),
                          );
                        }
                      } catch (error) {
                        if (dialogContext.mounted) {
                          setDialogState(() => submitting = false);
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(
                              content: Text('Could not void receipt: $error'),
                              backgroundColor: AppColors.error,
                            ),
                          );
                        }
                      }
                    },
              icon: submitting
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.block, size: 17),
              label: Text(submitting ? 'Voiding...' : 'Void Receipt'),
            ),
          ],
        ),
      ),
    );
    reasonController.dispose();
    if (confirmed == true && mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${sale.receiptNumber} was voided and stock was restored.'),
          backgroundColor: AppColors.primary,
        ),
      );
    }
  }

  void _openTransactionDetails(Sale s) {
    final deptColor = s.department == 'GROCERY' ? AppColors.grocery : AppColors.butchery;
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
                      Text(s.receiptNumber, style: AppText.sectionTitle),
                      Text('${Fmt.dateTime(s.dateTime)} · ${s.tillNumber}', style: AppText.bodyMuted),
                    ],
                  ),
                ),
                StatusBadge(
                  s.status.substring(0, 1).toUpperCase() + s.status.substring(1),
                  color: s.statusColor,
                ),
              ],
            ),
            const Divider(height: 22),
            _Row('Customer', s.customerName),
            _Row('Department', s.department == 'GROCERY' ? 'Grocery' : 'Butchery', valueColor: deptColor),
            _Row('Cashier', s.cashierName),
            _Row('Sale Type', s.saleType),
            _Row('Payment Method', s.paymentMethod),
            if (s.status == 'voided' && s.voidReason.isNotEmpty)
              _Row('Void Reason', s.voidReason, valueColor: AppColors.error),
            const Divider(height: 20),
            Text('${s.items.length} Line Items', style: AppText.microLabel),
            const SizedBox(height: 6),
            ...s.items.take(4).map((item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(child: Text('${item.productName} × ${Fmt.qty(item.quantity)} ${item.unit}', style: const TextStyle(fontSize: 13))),
                      Text(Fmt.usd(item.lineTotal), style: AppText.money),
                    ],
                  ),
                )),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total USD', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text(Fmt.usd(s.total), style: AppText.cardValue.copyWith(fontSize: 20)),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      try {
                        await FileExportService.saveReceiptPdf(s.receiptNumber);
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Receipt PDF saved.'), backgroundColor: AppColors.primary));
                      } on ApiException catch (error) {
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message), backgroundColor: AppColors.error));
                      }
                    },
                    icon: const Icon(Icons.download_outlined, size: 16),
                    label: const Text('PDF'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _viewReceipt(s);
                    },
                    icon: const Icon(Icons.receipt_long_outlined, size: 16),
                    label: const Text('View 80mm Receipt'),
                  ),
                ),
              ],
            ),
            if (DummyData.currentUser.isAdmin && s.status == 'completed') ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _voidSale(s);
                },
                icon: const Icon(Icons.block, size: 17),
                label: const Text('Void Wrong Receipt'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    final mobile = MediaQuery.sizeOf(context).width < 720;

    return ScreenFrame(
      eyebrow: 'Transactions',
      title: 'Sales & Receipts',
      description: 'Review completed, refunded and voided transactions across both departments.',
      actionLabel: 'Export Journal',
      actionIcon: Icons.download_outlined,
      onAction: _exportSales,
      child: Column(
        children: [
          SummaryRow(items: [
            ('COMPLETED REVENUE', Fmt.usd(DummyData.totalSales), AppColors.primary),
            ('TRANSACTIONS', '${DummyData.totalTransactions}', AppColors.ink),
            ('GROCERY', Fmt.usd(DummyData.grocerySales), AppColors.grocery),
            ('BUTCHERY', Fmt.usd(DummyData.butcherySales), AppColors.butchery),
          ]),
          const SizedBox(height: AppSpacing.md),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSearchField(
                    hint: 'Search receipt #, customer, or cashier',
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ...[('All', 'All Depts'), ('GROCERY', 'Grocery'), ('BUTCHERY', 'Butchery')].map((d) {
                          final active = _departmentFilter == d.$1;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(d.$2, style: TextStyle(fontSize: 11, color: active ? Colors.white : AppColors.ink)),
                              selected: active,
                              backgroundColor: Colors.white,
                              selectedColor: AppColors.primary,
                              side: BorderSide(color: active ? AppColors.primary : AppColors.border),
                              onSelected: (_) => setState(() => _departmentFilter = d.$1),
                            ),
                          );
                        }),
                        const SizedBox(width: 8),
                        ...['All', 'Completed', 'Refunded', 'Voided'].map((st) {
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
            const Card(child: EmptyState(icon: Icons.receipt_long_outlined, title: 'No matching sales found'))
          else if (mobile)
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final s = list[i];
                final deptColor = s.department == 'GROCERY' ? AppColors.grocery : AppColors.butchery;
                return Card(
                  child: InkWell(
                    onTap: () => _openTransactionDetails(s),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: deptColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(Icons.receipt_long_outlined, color: deptColor, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(s.receiptNumber, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                    const SizedBox(width: 6),
                                    Text('· ${s.department == 'GROCERY' ? 'Grocery' : 'Butchery'}', style: TextStyle(fontSize: 11, color: deptColor, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text('${s.customerName} · ${s.paymentMethod}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                                const SizedBox(height: 2),
                                Text(Fmt.dateTime(s.dateTime), style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(Fmt.usd(s.total), style: AppText.money.copyWith(fontSize: 15)),
                              const SizedBox(height: 6),
                              StatusBadge(
                                s.status.substring(0, 1).toUpperCase() + s.status.substring(1),
                                color: s.statusColor,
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
              columns: const ['Receipt #', 'Date & Time', 'Customer', 'Cashier / Till', 'Dept', 'Type', 'Payment', 'Total', 'Status', 'Receipt'],
              rows: list.map((s) => [
                Text(s.receiptNumber, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(Fmt.dateTime(s.dateTime)),
                Text(s.customerName),
                Text('${s.cashierName} · ${s.tillNumber}'),
                StatusBadge(s.department == 'GROCERY' ? 'Grocery' : 'Butchery', color: s.department == 'GROCERY' ? AppColors.grocery : AppColors.butchery),
                Text(s.saleType),
                Text(s.paymentMethod),
                moneyText(Fmt.usd(s.total)),
                StatusBadge(s.status.substring(0, 1).toUpperCase() + s.status.substring(1), color: s.statusColor),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 10)),
                  onPressed: () => _viewReceipt(s),
                  icon: const Icon(Icons.receipt_long, size: 14),
                  label: const Text('View', style: TextStyle(fontSize: 11)),
                ),
              ]).toList(),
            ),
        ],
      ),
    );
  }

  Future<void> _exportSales() async {
    try {
      await FileExportService.saveSalesExcel();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sales Excel file saved.'), backgroundColor: AppColors.primary));
    } on ApiException catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message), backgroundColor: AppColors.error));
    }
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.valueColor});
  final String label, value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppText.bodyMuted),
            Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: valueColor ?? AppColors.ink)),
          ],
        ),
      );
}
