import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../core/file_export_service.dart';
import '../core/api_service.dart';
import '../widgets/shared.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});
  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  String _query = '';
  String _departmentFilter = 'All';
  String _statusFilter = 'All';

  List<Product> get _filtered {
    return DummyData.products.where((p) {
      if (!p.isActive) return false;
      if (_departmentFilter != 'All' && p.department != _departmentFilter) return false;
      if (_statusFilter == 'Low Stock' && !p.isLowStock) return false;
      if (_statusFilter == 'Out of Stock' && !p.isOutOfStock) return false;
      if (_statusFilter == 'In Stock' && (p.isLowStock || p.isOutOfStock)) return false;

      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        return p.name.toLowerCase().contains(q) || p.sku.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }

  void _adjustStock([Product? initialProd]) async {
    final prods = DummyData.products.where((p) => p.isActive).toList();
    Product selectedProd = initialProd ?? prods.first;
    String mode = 'Add';
    final qtyController = TextEditingController(text: '5');
    String reason = 'Stocktake Variance';

    await showAppSheetOrDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) {
          final delta = double.tryParse(qtyController.text) ?? 0.0;
          final current = selectedProd.stock;
          final next = mode == 'Add' ? current + delta : current - delta;
          final canApply = delta > 0 && next >= 0;

          final content = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Select Product', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              DropdownButtonFormField<Product>(
                initialValue: selectedProd,
                isExpanded: true,
                items: prods
                    .map((p) => DropdownMenuItem(
                          value: p,
                          child: Text('${p.name} (${p.stockDisplay})', style: const TextStyle(fontSize: 13)),
                        ))
                    .toList(),
                onChanged: (p) => setDState(() => selectedProd = p!),
                decoration: const InputDecoration(isDense: true),
              ),
              const SizedBox(height: 14),
              SegmentedTabBar(
                tabs: const ['Add Stock (+)', 'Subtract Stock (-)'],
                selectedIndex: mode == 'Add' ? 0 : 1,
                onChanged: (i) => setDState(() => mode = i == 0 ? 'Add' : 'Subtract'),
              ),
              const SizedBox(height: 14),
              const Text('Quantity', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: qtyController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(isDense: true, suffixText: selectedProd.unit),
                onChanged: (_) => setDState(() {}),
              ),
              const SizedBox(height: 14),
              const Text('Reason', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: reason,
                items: ['Stocktake Variance', 'Damaged Goods / Spoilage', 'Supplier Return', 'Internal Transfer / Promo', 'Correct Count Error']
                    .map((r) => DropdownMenuItem(value: r, child: Text(r, style: const TextStyle(fontSize: 13))))
                    .toList(),
                onChanged: (r) => setDState(() => reason = r!),
                decoration: const InputDecoration(isDense: true),
              ),
              const SizedBox(height: 16),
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
                    Text('Current: ${Fmt.qty(current, isWeighed: selectedProd.isWeighed)} ${selectedProd.unit}', style: const TextStyle(fontSize: 12)),
                    const Icon(Icons.arrow_forward, size: 14, color: AppColors.muted),
                    Text(
                      'New: ${Fmt.qty(next, isWeighed: selectedProd.isWeighed)} ${selectedProd.unit}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: next < 0 ? AppColors.error : AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          void apply() {
            if (!canApply) return;
            setState(() {
              final idx = DummyData.products.indexWhere((p) => p.id == selectedProd.id);
              if (idx != -1) {
                DummyData.products[idx] = Product(
                  id: selectedProd.id,
                  name: selectedProd.name,
                  sku: selectedProd.sku,
                  barcode: selectedProd.barcode,
                  plu: selectedProd.plu,
                  category: selectedProd.category,
                  department: selectedProd.department,
                  unit: selectedProd.unit,
                  costPrice: selectedProd.costPrice,
                  retailPrice: selectedProd.retailPrice,
                  wholesalePrice: selectedProd.wholesalePrice,
                  stock: next,
                  reorderLevel: selectedProd.reorderLevel,
                  isWeighed: selectedProd.isWeighed,
                  isActive: selectedProd.isActive,
                );
              }
            });
            Navigator.pop(ctx);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Adjusted ${selectedProd.name} to ${Fmt.qty(next, isWeighed: selectedProd.isWeighed)} ${selectedProd.unit} ($reason)'),
                backgroundColor: AppColors.primary,
              ),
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
                          const Expanded(child: Text('Adjust Stock', style: AppText.sectionTitle)),
                          IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Flexible(child: SingleChildScrollView(child: content)),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel'))),
                          const SizedBox(width: 12),
                          Expanded(flex: 2, child: ElevatedButton(onPressed: canApply ? apply : null, child: const Text('Apply Adjustment'))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return AlertDialog(
            title: const Text('Adjust Stock', style: AppText.sectionTitle),
            content: SizedBox(width: 440, child: content),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(onPressed: canApply ? apply : null, child: const Text('Apply Adjustment')),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prods = _filtered;
    final mobile = MediaQuery.sizeOf(context).width < 720;

    return ScreenFrame(
      eyebrow: 'Stock Control',
      title: 'Inventory & Stock',
      description: 'Live on-hand quantities, reorder thresholds, and asset cost valuation.',
      actionLabel: 'Adjust Stock',
      actionIcon: Icons.tune_rounded,
      onAction: () => _adjustStock(),
      secondaryActionLabel: 'Export Valuation',
      onSecondaryAction: () async {
        try {
          await FileExportService.saveInventoryExcel();
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Inventory Excel file saved.'), backgroundColor: AppColors.primary));
        } on ApiException catch (error) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message), backgroundColor: AppColors.error));
        }
      },
      child: Column(
        children: [
          ResponsiveKpiGrid(
            mobileColumns: 2,
            desktopColumns: 4,
            cards: [
              KpiCard(
                label: 'Total products',
                value: '${DummyData.activeProductCount}',
                icon: Icons.inventory_2_outlined,
                color: AppColors.ink,
              ),
              KpiCard(
                label: 'Cost valuation',
                value: Fmt.usd(DummyData.inventoryCostValue),
                icon: Icons.warehouse_outlined,
                color: AppColors.primary,
              ),
              KpiCard(
                label: 'Low stock',
                value: '${DummyData.lowStockCount}',
                icon: Icons.warning_amber_rounded,
                color: AppColors.warning,
              ),
              KpiCard(
                label: 'Out of stock',
                value: '${DummyData.outOfStockCount}',
                icon: Icons.remove_shopping_cart_outlined,
                color: AppColors.error,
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
                    hint: 'Search product or SKU',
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
                        ...['All', 'In Stock', 'Low Stock', 'Out of Stock'].map((s) {
                          final active = _statusFilter == s;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(s == 'All' ? 'All Status' : s, style: TextStyle(fontSize: 11, color: active ? Colors.white : AppColors.ink)),
                              selected: active,
                              backgroundColor: Colors.white,
                              selectedColor: AppColors.darkForest,
                              side: BorderSide(color: active ? AppColors.darkForest : AppColors.border),
                              onSelected: (_) => setState(() => _statusFilter = s),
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

          if (prods.isEmpty)
            const Card(child: EmptyState(icon: Icons.warehouse_outlined, title: 'No inventory items match filters'))
          else if (mobile)
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: prods.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final p = prods[i];
                final thresholdRatio = p.reorderLevel > 0 ? (p.stock / (p.reorderLevel * 2)).clamp(0.0, 1.0) : 1.0;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${p.sku} · ${p.department == 'GROCERY' ? 'Grocery' : 'Butchery'}',
                                    style: const TextStyle(fontSize: 12, color: AppColors.muted),
                                  ),
                                ],
                              ),
                            ),
                            StatusBadge(
                              p.isOutOfStock ? 'Out of stock' : p.isLowStock ? 'Low stock' : 'In stock',
                              color: p.statusColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Text(
                              p.stockDisplay,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: p.isOutOfStock ? AppColors.error : AppColors.ink,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('· Reorder at ${Fmt.qty(p.reorderLevel)}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                            const Spacer(),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                              ),
                              onPressed: () => _adjustStock(p),
                              child: const Text('Adjust', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: thresholdRatio,
                          minHeight: 5,
                          color: p.statusColor,
                          backgroundColor: AppColors.backgroundAlt,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  ),
                );
              },
            )
          else
            DataPanel(
              columns: const ['Product', 'SKU', 'Department', 'On Hand', 'Unit', 'Reorder At', 'Cost Value', 'Retail Value', 'Status', 'Action'],
              rows: prods.map((p) {
                return [
                  Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(p.sku),
                  StatusBadge(p.department == 'GROCERY' ? 'Grocery' : 'Butchery', color: p.department == 'GROCERY' ? AppColors.grocery : AppColors.butchery),
                  Text(Fmt.qty(p.stock, isWeighed: p.isWeighed), style: TextStyle(fontWeight: FontWeight.w700, color: p.isOutOfStock ? AppColors.error : AppColors.ink)),
                  Text(p.unit),
                  Text(Fmt.qty(p.reorderLevel)),
                  moneyText(Fmt.usd(p.costPrice * p.stock)),
                  moneyText(Fmt.usd(p.retailPrice * p.stock)),
                  StatusBadge(p.isOutOfStock ? 'Out of stock' : p.isLowStock ? 'Low stock' : 'In stock', color: p.statusColor),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 10)),
                    onPressed: () => _adjustStock(p),
                    child: const Text('Adjust', style: TextStyle(fontSize: 11)),
                  ),
                ];
              }).toList(),
            ),
        ],
      ),
    );
  }
}
