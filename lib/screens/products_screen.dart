import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../core/file_export_service.dart';
import '../core/api_service.dart';
import '../widgets/shared.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  String _query = '';
  String _departmentFilter = 'All';
  String _categoryFilter = 'All';
  String _statusFilter = 'All';

  List<Product> get _filtered {
    return DummyData.products.where((p) {
      if (_departmentFilter != 'All' && p.department != _departmentFilter) return false;
      if (_categoryFilter != 'All' && p.category != _categoryFilter) return false;
      if (_statusFilter == 'Active' && !p.isActive) return false;
      if (_statusFilter == 'Inactive' && p.isActive) return false;
      if (_statusFilter == 'Low Stock' && !p.isLowStock) return false;
      if (_statusFilter == 'Out of Stock' && !p.isOutOfStock) return false;

      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        return p.name.toLowerCase().contains(q) ||
            p.sku.toLowerCase().contains(q) ||
            (p.barcode?.toLowerCase().contains(q) ?? false) ||
            (p.plu?.toLowerCase().contains(q) ?? false);
      }
      return true;
    }).toList();
  }

  void _addProduct() async {
    final result = await showFormDialog(
      context,
      'Add New Product',
      ['Product Name', 'SKU', 'Barcode / PLU', 'Department', 'Category', 'Unit', 'Cost Price', 'Retail Price', 'Wholesale Price', 'Opening Stock', 'Reorder Alert Level'],
      dropdownFields: ['Department', 'Unit'],
      dropdownOptions: {
        'Department': ['GROCERY', 'BUTCHERY'],
        'Unit': ['piece', 'pack', 'bottle', 'can', 'bag', 'kg', 'loaf', 'tub'],
      },
      saveLabel: 'Create Product',
    );

    if (result != null && result['Product Name']?.isNotEmpty == true) {
      final category = result['Category']?.trim() ?? '';
      if (category.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Enter a category for the product.'),
          backgroundColor: AppColors.error,
        ));
        return;
      }
      final isButchery = result['Department'] == 'BUTCHERY';
      final name = result['Product Name']!;
      final sku = result['SKU']?.isNotEmpty == true
            ? result['SKU']!
            : (isButchery ? 'BT-${1000 + DummyData.products.length}' : 'GR-${1000 + DummyData.products.length}');
      try {
        await ApiService.instance.createProduct(
          name: name,
          sku: sku,
          barcode: result['Barcode / PLU'],
          categoryName: category,
          department: result['Department'] ?? 'GROCERY',
          unitCode: result['Unit'] ?? (isButchery ? 'kg' : 'bag'),
          costPrice: double.tryParse(result['Cost Price'] ?? '0') ?? 0.0,
          retailPrice: double.tryParse(result['Retail Price'] ?? '0') ?? 0.0,
          wholesalePrice: double.tryParse(result['Wholesale Price'] ?? '0') ?? 0.0,
          openingStock: double.tryParse(result['Opening Stock'] ?? '0') ?? 0.0,
          reorderLevel: double.tryParse(result['Reorder Alert Level'] ?? '10') ?? 10.0,
        );
        if (mounted) {
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Added $name'), backgroundColor: AppColors.primary),
          );
        }
      } on ApiException catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message), backgroundColor: AppColors.error),
        );
      }
    }
  }

  void _editProduct(Product p) async {
    final result = await showFormDialog(
      context,
      'Edit ${p.name}',
      ['Product Name', 'Cost Price', 'Retail Price', 'Wholesale Price', 'Reorder Level'],
      initial: {
        'Product Name': p.name,
        'Cost Price': p.costPrice.toStringAsFixed(2),
        'Retail Price': p.retailPrice.toStringAsFixed(2),
        'Wholesale Price': p.wholesalePrice.toStringAsFixed(2),
        'Reorder Level': p.reorderLevel.toStringAsFixed(0),
      },
      saveLabel: 'Save Changes',
    );

    if (result != null) {
      setState(() {
        final idx = DummyData.products.indexWhere((x) => x.id == p.id);
        if (idx != -1) {
          DummyData.products[idx] = Product(
            id: p.id,
            name: result['Product Name'] ?? p.name,
            sku: p.sku,
            barcode: p.barcode,
            plu: p.plu,
            category: p.category,
            department: p.department,
            unit: p.unit,
            costPrice: double.tryParse(result['Cost Price'] ?? '') ?? p.costPrice,
            retailPrice: double.tryParse(result['Retail Price'] ?? '') ?? p.retailPrice,
            wholesalePrice: double.tryParse(result['Wholesale Price'] ?? '') ?? p.wholesalePrice,
            stock: p.stock,
            reorderLevel: double.tryParse(result['Reorder Level'] ?? '') ?? p.reorderLevel,
            isWeighed: p.isWeighed,
            isActive: p.isActive,
          );
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Product updated'), backgroundColor: AppColors.primary),
        );
      }
    }
  }

  void _showDetails(Product p) {
    final catColor = AppColors.categoryColor(p.category);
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
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: catColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(p.isWeighed ? Icons.scale : Icons.inventory_2_outlined, color: catColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: AppText.sectionTitle),
                      Text('${p.sku}${p.barcode != null ? ' · ${p.barcode}' : ''}', style: AppText.bodyMuted),
                    ],
                  ),
                ),
                StatusBadge(p.statusLabel, color: p.statusColor),
              ],
            ),
            const Divider(height: 24),
            _DetailRow('Department', p.department == 'GROCERY' ? 'Grocery' : 'Butchery'),
            _DetailRow('Category', p.category),
            _DetailRow('On-hand stock', p.stockDisplay),
            _DetailRow('Reorder threshold', '${Fmt.qty(p.reorderLevel)} ${p.unit}'),
            _DetailRow('Cost price', Fmt.usd(p.costPrice)),
            _DetailRow('Retail price', Fmt.usd(p.retailPrice)),
            _DetailRow('Wholesale price', Fmt.usd(p.wholesalePrice)),
            const SizedBox(height: 18),
            Row(
              children: [
                if (p.isActive)
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _deleteProduct(p);
                      },
                      child: const Text('Deactivate'),
                    ),
                  ),
                if (p.isActive) const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _editProduct(p);
                    },
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit Product'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _deleteProduct(Product p) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Deactivate Product?', style: AppText.sectionTitle),
        content: Text('Are you sure you want to deactivate "${p.name}"? It will be hidden from active POS registers.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              setState(() {
                final idx = DummyData.products.indexWhere((x) => x.id == p.id);
                if (idx != -1) {
                  DummyData.products[idx] = Product(
                    id: p.id,
                    name: p.name,
                    sku: p.sku,
                    barcode: p.barcode,
                    plu: p.plu,
                    category: p.category,
                    department: p.department,
                    unit: p.unit,
                    costPrice: p.costPrice,
                    retailPrice: p.retailPrice,
                    wholesalePrice: p.wholesalePrice,
                    stock: p.stock,
                    reorderLevel: p.reorderLevel,
                    isWeighed: p.isWeighed,
                    isActive: false,
                  );
                }
              });
              Navigator.pop(ctx);
            },
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prods = _filtered;
    final mobile = MediaQuery.sizeOf(context).width < 720;

    return ScreenFrame(
      eyebrow: 'Catalogue',
      title: 'Products Catalogue',
      description: 'Manage grocery lines, butchery cuts, barcodes, cost and pricing rules.',
      actionLabel: 'Add product',
      actionIcon: Icons.add_box_outlined,
      onAction: _addProduct,
      secondaryActionLabel: 'Export Excel',
      onSecondaryAction: () async {
        try {
          await FileExportService.saveInventoryExcel();
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Product and inventory Excel file saved.'), backgroundColor: AppColors.primary));
        } on ApiException catch (error) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message), backgroundColor: AppColors.error));
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SummaryRow(items: [
            ('TOTAL PRODUCTS', '${DummyData.products.length}', AppColors.ink),
            ('GROCERY', '${DummyData.products.where((p) => p.isGrocery).length}', AppColors.grocery),
            ('BUTCHERY', '${DummyData.products.where((p) => p.isButchery).length}', AppColors.butchery),
            ('LOW / OUT', '${DummyData.lowStockCount + DummyData.outOfStockCount}', AppColors.warning),
          ]),
          const SizedBox(height: AppSpacing.md),

          // Search & Filter Bar
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSearchField(
                    hint: 'Search name, SKU, barcode, or PLU',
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
                              label: Text(
                                d.$2,
                                style: TextStyle(fontSize: 11, color: active ? Colors.white : AppColors.ink),
                              ),
                              selected: active,
                              backgroundColor: Colors.white,
                              selectedColor: AppColors.primary,
                              side: BorderSide(color: active ? AppColors.primary : AppColors.border),
                              onSelected: (_) => setState(() => _departmentFilter = d.$1),
                            ),
                          );
                        }),
                        const SizedBox(width: 6),
                        DropdownButton<String>(
                          value: _categoryFilter,
                          underline: const SizedBox(),
                          items: ['All', ...DummyData.categories.map((c) => c.name)]
                              .map((c) => DropdownMenuItem(value: c, child: Text(c == 'All' ? 'All Categories' : c, style: const TextStyle(fontSize: 12))))
                              .toList(),
                          onChanged: (v) => setState(() => _categoryFilter = v!),
                        ),
                        const SizedBox(width: 10),
                        DropdownButton<String>(
                          value: _statusFilter,
                          underline: const SizedBox(),
                          items: ['All', 'Active', 'Inactive', 'Low Stock', 'Out of Stock']
                              .map((s) => DropdownMenuItem(value: s, child: Text(s == 'All' ? 'All Status' : s, style: const TextStyle(fontSize: 12))))
                              .toList(),
                          onChanged: (v) => setState(() => _statusFilter = v!),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          if (prods.isEmpty)
            Card(
              child: EmptyState(
                icon: Icons.inventory_2_outlined,
                title: 'No matching products',
                subtitle: 'Try adjusting your search or filters.',
                actionLabel: 'Clear filters',
                onAction: () => setState(() {
                  _query = '';
                  _departmentFilter = 'All';
                  _categoryFilter = 'All';
                  _statusFilter = 'All';
                }),
              ),
            )
          else if (mobile)
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: prods.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final p = prods[i];
                final catColor = AppColors.categoryColor(p.category);
                return Card(
                  child: InkWell(
                    onTap: () => _showDetails(p),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: catColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              p.isWeighed ? Icons.scale : Icons.inventory_2_outlined,
                              color: catColor,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(p.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 3),
                                Text(
                                  '${p.sku} · ${p.department == 'GROCERY' ? 'Grocery' : 'Butchery'} · ${p.stockDisplay}',
                                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                                ),
                                const SizedBox(height: 6),
                                StatusBadge(p.statusLabel, color: p.statusColor),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(Fmt.usd(p.retailPrice), style: AppText.money.copyWith(fontSize: 15)),
                              Text('Cost ${Fmt.usd(p.costPrice)}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                              PopupMenuButton<String>(
                                padding: EdgeInsets.zero,
                                icon: const Icon(Icons.more_horiz, size: 18, color: AppColors.muted),
                                onSelected: (v) {
                                  if (v == 'view') _showDetails(p);
                                  if (v == 'edit') _editProduct(p);
                                  if (v == 'delete') _deleteProduct(p);
                                },
                                itemBuilder: (_) => [
                                  const PopupMenuItem(value: 'view', child: Text('View details')),
                                  const PopupMenuItem(value: 'edit', child: Text('Edit product')),
                                  if (p.isActive)
                                    const PopupMenuItem(value: 'delete', child: Text('Deactivate', style: TextStyle(color: AppColors.error))),
                                ],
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
              columns: const ['Product', 'SKU / PLU', 'Category', 'Dept', 'Cost', 'Retail', 'Wholesale', 'Stock', 'Status', 'Actions'],
              rows: prods.map((p) {
                final catColor = AppColors.categoryColor(p.category);
                return [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(color: catColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                      child: Icon(p.isWeighed ? Icons.scale : Icons.inventory_2_outlined, size: 14, color: catColor),
                    ),
                    const SizedBox(width: 8),
                    Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ]),
                  Text(p.sku + (p.plu != null ? ' (PLU ${p.plu})' : '')),
                  StatusBadge(p.category, color: catColor),
                  StatusBadge(p.department == 'GROCERY' ? 'Grocery' : 'Butchery', color: p.department == 'GROCERY' ? AppColors.grocery : AppColors.butchery),
                  moneyText(Fmt.usd(p.costPrice)),
                  moneyText(Fmt.usd(p.retailPrice)),
                  moneyText(Fmt.usd(p.wholesalePrice)),
                  Text(p.stockDisplay, style: TextStyle(fontWeight: FontWeight.w600, color: p.isOutOfStock ? AppColors.error : AppColors.ink)),
                  StatusBadge(p.statusLabel, color: p.statusColor),
                  actionIcons(
                    onView: () => _showDetails(p),
                    onEdit: () => _editProduct(p),
                    onDelete: p.isActive ? () => _deleteProduct(p) : null,
                  ),
                ];
              }).toList(),
            ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppText.bodyMuted),
            Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink)),
          ],
        ),
      );
}
