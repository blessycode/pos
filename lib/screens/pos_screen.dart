import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../core/api_service.dart';
import '../core/offline_store.dart';
import '../widgets/shared.dart';
import 'receipt_screen.dart';
import 'login_screen.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key, required this.department, this.embedded = false});
  final String department;
  final bool embedded;
  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  late String _department = widget.department;
  String _query = '';
  String _selectedCategory = 'All';
  String _saleType = 'RETAIL';
  String? _selectedCustomerId;
  String _selectedCustomerName = 'Walk-in Customer';
  final List<CartItem> _cart = [];
  double _discountPercent = 0;
  final List<HeldSale> _heldSales = [];
  bool _showMobileCart = false;
  final _searchFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _loadHeldSales();
  }

  Future<void> _loadHeldSales() async {
    await OfflineStore.instance.loadProducts();
    final held = await OfflineStore.instance.loadHeldSales();
    if (!mounted) return;
    setState(() {
      _heldSales
        ..clear()
        ..addAll(held);
    });
  }

  bool get _isGrocery => _department == 'GROCERY';
  Color get _accent => _isGrocery ? AppColors.grocery : AppColors.butchery;
  String get _deptLabel => _isGrocery ? 'Grocery' : 'Butchery';

  List<Product> get _filteredProducts {
    var prods = DummyData.products
        .where((p) => p.isActive && p.department == _department)
        .toList();
    if (_selectedCategory != 'All') {
      prods = prods.where((p) => p.category == _selectedCategory).toList();
    }
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      prods = prods
          .where(
            (p) =>
                p.name.toLowerCase().contains(q) ||
                p.sku.toLowerCase().contains(q) ||
                (p.barcode?.toLowerCase().contains(q) ?? false) ||
                (p.plu?.toLowerCase().contains(q) ?? false),
          )
          .toList();
    }
    return prods;
  }

  List<String> get _categories {
    final cats =
        DummyData.products
            .where((p) => p.isActive && p.department == _department)
            .map((p) => p.category)
            .toSet()
            .toList()
          ..sort();
    return ['All', ...cats];
  }

  // ─── Cart calculations ─────────────────────────────
  double get _subtotal => _cart.fold(0.0, (sum, item) => sum + item.lineTotal);
  double get _discountAmount =>
      double.parse((_subtotal * _discountPercent / 100).toStringAsFixed(2));
  double get _tax => double.parse(
    _cart
        .fold(
          0.0,
          (sum, item) => sum + item.lineTotal * item.product.taxRate / 100,
        )
        .toStringAsFixed(2),
  );
  double get _totalUSD =>
      double.parse((_subtotal - _discountAmount + _tax).toStringAsFixed(2));
  double? get _totalZWG => DummyData.exchangeRate != null
      ? double.parse((_totalUSD * DummyData.exchangeRate!).toStringAsFixed(2))
      : null;

  void _addProduct(Product p) {
    if (p.isOutOfStock) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${p.name} is out of stock'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (p.isWeighed) {
      _showWeighedDialog(p);
      return;
    }

    setState(() {
      final existing = _cart.where((c) => c.product.id == p.id).firstOrNull;
      final price = _saleType == 'RETAIL' ? p.retailPrice : p.wholesalePrice;
      if (existing != null) {
        if (existing.quantity + 1 > p.stock) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Only ${Fmt.qty(p.stock)} ${p.unit}(s) available'),
              backgroundColor: AppColors.warning,
            ),
          );
          return;
        }
        existing.quantity += 1;
      } else {
        _cart.add(CartItem(product: p, quantity: 1, unitPrice: price));
      }
    });
  }

  void _showWeighedDialog(Product p) {
    final controller = TextEditingController(text: '1.000');
    final price = _saleType == 'RETAIL' ? p.retailPrice : p.wholesalePrice;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) {
          final qty = double.tryParse(controller.text) ?? 0;
          final lineTotal = double.parse((qty * price).toStringAsFixed(2));
          final valid = qty > 0 && qty <= p.stock;

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Row(
              children: [
                Icon(Icons.scale, color: _accent, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    p.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 360,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _accent.withValues(alpha: .05),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'WEIGHT (${p.unit.toUpperCase()})',
                          style: TextStyle(
                            color: _accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: controller,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                          ),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                          ),
                          onChanged: (_) => setDState(() {}),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Unit price',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        Fmt.usd(price),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Available stock',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        '${Fmt.qty(p.stock, isWeighed: true)} ${p.unit}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Line total',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        Fmt.usd(lineTotal),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: _accent,
                        ),
                      ),
                    ],
                  ),
                  if (!valid && qty > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        'Exceeds available stock',
                        style: TextStyle(color: AppColors.error, fontSize: 11),
                      ),
                    ),
                ],
              ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: valid
                    ? () {
                        setState(() {
                          final existing = _cart
                              .where((c) => c.product.id == p.id)
                              .firstOrNull;
                          if (existing != null) {
                            existing.quantity += qty;
                          } else {
                            _cart.add(
                              CartItem(
                                product: p,
                                quantity: qty,
                                unitPrice: price,
                              ),
                            );
                          }
                        });
                        Navigator.pop(ctx);
                      }
                    : null,
                child: const Text('Add to cart'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _changeQuantity(CartItem item, double delta) {
    setState(() {
      final newQty = double.parse((item.quantity + delta).toStringAsFixed(3));
      if (newQty <= 0) {
        _cart.remove(item);
      } else if (newQty > item.product.stock) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Only ${Fmt.qty(item.product.stock, isWeighed: item.product.isWeighed)} available',
            ),
            backgroundColor: AppColors.warning,
          ),
        );
      } else {
        item.quantity = newQty;
      }
    });
  }

  void _removeItem(CartItem item) {
    setState(() => _cart.remove(item));
  }

  void _clearCart() {
    if (_cart.isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Clear basket?',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: const Text(
          'All items will be removed from the current order.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              setState(() {
                _cart.clear();
                _discountPercent = 0;
              });
              Navigator.pop(ctx);
            },
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

  Future<void> _holdSale() async {
    if (_cart.isEmpty) return;
    final held = HeldSale(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      heldAt: DateTime.now(),
      customerName: _selectedCustomerName,
      customerId: _selectedCustomerId,
      items: List.from(_cart),
      department: _department,
      total: _totalUSD,
      saleType: _saleType,
      discountPercent: _discountPercent,
    );
    await OfflineStore.instance.saveHeldSale(held);
    if (!mounted) return;
    setState(() {
      _heldSales.add(held);
      _cart.clear();
      _discountPercent = 0;
      _selectedCustomerId = null;
      _selectedCustomerName = 'Walk-in Customer';
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sale held successfully'),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  void _showHeldSales() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.pause_circle_outline, color: AppColors.primary),
            const SizedBox(width: 10),
            Text(
              'Held Sales (${_heldSales.length})',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ],
        ),
        content: SizedBox(
          width: 450,
          child: _heldSales.isEmpty
              ? const EmptyState(
                  icon: Icons.pause_circle_outline,
                  title: 'No held sales',
                )
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: _heldSales.length,
                  itemBuilder: (_, i) {
                    final h = _heldSales[i];
                    Future<void> continueSale() async {
                      if (_cart.isNotEmpty) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Hold or clear the current sale before continuing another one.'),
                            backgroundColor: AppColors.warning,
                          ),
                        );
                        return;
                      }
                      await OfflineStore.instance.deleteHeldSale(h.id);
                      if (!mounted || !ctx.mounted) return;
                      setState(() {
                        _cart
                          ..clear()
                          ..addAll(h.items);
                        _department = h.department;
                        _saleType = h.saleType;
                        _discountPercent = h.discountPercent;
                        _selectedCustomerName = h.customerName ?? 'Walk-in Customer';
                        _selectedCustomerId = h.customerId;
                        _heldSales.removeWhere((sale) => sale.id == h.id);
                        _showMobileCart = true;
                      });
                      Navigator.pop(ctx);
                    }

                    Future<void> removeSale() async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (confirmCtx) => AlertDialog(
                          title: const Text('Remove held sale?'),
                          content: Text(
                            'Remove the held sale for ${h.customerName ?? 'Walk-in'}? This cannot be undone.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(confirmCtx, false),
                              child: const Text('Cancel'),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                              onPressed: () => Navigator.pop(confirmCtx, true),
                              child: const Text('Remove'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true) return;
                      await OfflineStore.instance.deleteHeldSale(h.id);
                      if (!mounted) return;
                      setState(() => _heldSales.removeWhere((sale) => sale.id == h.id));
                      if (ctx.mounted) Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Held sale removed'),
                          backgroundColor: AppColors.primary,
                        ),
                      );
                    }
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        onTap: continueSale,
                        leading: CircleAvatar(
                          backgroundColor: _accent.withValues(alpha: .1),
                          child: Text(
                            '${h.items.length}',
                            style: TextStyle(
                              color: _accent,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        title: Text(
                          h.customerName ?? 'Walk-in',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          '${Fmt.time(h.heldAt)} · ${h.saleType} · ${Fmt.usd(h.total)}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              height: 28,
                              child: TextButton.icon(
                                onPressed: removeSale,
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.error,
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                ),
                                icon: const Icon(Icons.delete_outline, size: 14),
                                label: const Text('Remove', style: TextStyle(fontSize: 10)),
                              ),
                            ),
                            SizedBox(
                              height: 28,
                              child: ElevatedButton(
                                onPressed: continueSale,
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  minimumSize: const Size(0, 28),
                                ),
                                child: const Text('Continue', style: TextStyle(fontSize: 10)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showCheckout() {
    // Check for open cash session (dummy: always open for admin)
    if (_cart.isEmpty) return;

    showDialog(
      context: context,
      builder: (ctx) => _PaymentDialog(
        totalUSD: _totalUSD,
        totalZWG: _totalZWG,
        exchangeRate: DummyData.exchangeRate,
        customerName: _selectedCustomerName,
        customerId: _selectedCustomerId,
        department: _department,
        accent: _accent,
        onComplete: (method, tendered, change) async {
          try {
            final saleId = await ApiService.instance.checkout(
              department: _department, saleType: _saleType,
              customerId: _selectedCustomerId, customerName: _selectedCustomerName,
              discount: _discountAmount, paymentMethod: method, amount: tendered,
              items: _cart.map((c) => {'product_id': c.product.id, 'quantity': c.quantity}).toList(),
            );
            if (!ctx.mounted) return;
            Navigator.pop(ctx);
            _showReceipt(saleId);
          } on ApiException catch (error) {
            if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(error.message), backgroundColor: AppColors.error));
          }
        },
      ),
    );
  }

  void _showReceipt(String saleId) {
    final receipt = DummyData.sales.firstWhere((sale) => sale.id == saleId);

    // Clear cart
    setState(() {
      _cart.clear();
      _discountPercent = 0;
      _selectedCustomerId = null;
      _selectedCustomerName = 'Walk-in Customer';
      _showMobileCart = false;
    });

    // Show receipt
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReceiptScreen(
          sale: receipt,
          onNewSale: () => Navigator.pop(context),
        ),
      ),
    );
  }

  void _showCustomerPicker() {
    showDialog(
      context: context,
      builder: (ctx) => _CustomerPickerDialog(
        onSelect: (id, name) {
          setState(() {
            _selectedCustomerId = id;
            _selectedCustomerName = name;
          });
          Navigator.pop(ctx);
        },
      ),
    );
  }

  void _showDiscountDialog() {
    final controller = TextEditingController(
      text: _discountPercent.toStringAsFixed(1),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Apply Discount',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Discount %',
                  suffixText: '%',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Applied to subtotal of ${Fmt.usd(_subtotal)}',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final v = double.tryParse(controller.text) ?? 0;
              if (v >= 0 && v <= 100) {
                setState(() => _discountPercent = v);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 850;

    return Scaffold(
      body: Column(
        children: [
          // ─── POS Header ──────────────────────────
          Container(
            color: _accent,
            child: SafeArea(
              bottom: false,
              top: !widget.embedded,
              child: _PosHeader(
                department: _department,
                deptLabel: _deptLabel,
                accent: _accent,
                isAdmin: DummyData.currentUser.isAdmin,
                onSwitchDept: DummyData.currentUser.isAdmin
                    ? () {
                        setState(
                          () =>
                              _department = _isGrocery ? 'BUTCHERY' : 'GROCERY',
                        );
                      }
                    : null,
                onAdmin: !widget.embedded ? () => Navigator.pop(context) : null,
                onLogout: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                },
                heldCount: _heldSales.length,
                onHeldSales: _showHeldSales,
              ),
            ),
          ),
          // ─── Main content ────────────────────────
          Expanded(
            child: wide
                ? Row(
                    children: [
                      Expanded(flex: 3, child: _productBrowser()),
                      const VerticalDivider(width: 1),
                      SizedBox(width: 400, child: _cartPanel()),
                    ],
                  )
                : Stack(
                    children: [
                      _productBrowser(),
                      if (_showMobileCart)
                        Positioned.fill(
                          child: GestureDetector(
                            onTap: () =>
                                setState(() => _showMobileCart = false),
                            child: Container(color: Colors.black54),
                          ),
                        ),
                      if (_showMobileCart)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: MediaQuery.sizeOf(context).height * 0.75,
                          child: Material(
                            elevation: 8,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(20),
                            ),
                            child: ClipRRect(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(20),
                              ),
                              child: _cartPanel(),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          // Mobile cart button
          if (!wide)
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: const Border(
                  top: BorderSide(color: AppColors.borderLight),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .05),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _accent,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: () =>
                              setState(() => _showMobileCart = !_showMobileCart),
                          icon: Badge(
                            label: Text('${_cart.length}'),
                            isLabelVisible: _cart.isNotEmpty,
                            child: const Icon(
                              Icons.shopping_cart_outlined,
                              size: 20,
                            ),
                          ),
                          label: Text(
                            _cart.isEmpty
                                ? 'Cart is empty'
                                : '${Fmt.usd(_totalUSD)} · ${_cart.length} items · View Cart',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _productBrowser() {
    final prods = _filteredProducts;

    return Column(
      children: [
        // Search
        Padding(
          padding: const EdgeInsets.all(14),
          child: TextField(
            focusNode: _searchFocus,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Scan barcode or search products',
              suffixIcon: IconButton(
                icon: const Icon(Icons.qr_code_scanner),
                onPressed: () {},
              ),
            ),
          ),
        ),
        // Category chips
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: _categories
                .map(
                  (cat) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        cat,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _selectedCategory == cat
                              ? Colors.white
                              : AppColors.ink,
                        ),
                      ),
                      selected: _selectedCategory == cat,
                      backgroundColor: Colors.white,
                      selectedColor: _accent,
                      side: BorderSide(
                        color: _selectedCategory == cat
                            ? _accent
                            : AppColors.border,
                      ),
                      onSelected: (_) =>
                          setState(() => _selectedCategory = cat),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 8),
        // Product list
        Expanded(
          child: prods.isEmpty
              ? EmptyState(
                  icon: Icons.search_off,
                  title: 'No products found',
                  subtitle: 'Try a different search or category',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  itemCount: prods.length,
                  separatorBuilder: (_, index) => const SizedBox(height: 6),
                  itemBuilder: (_, i) {
                    final p = prods[i];
                    final catColor = AppColors.categoryColor(p.category);
                    return Card(
                      margin: EdgeInsets.zero,
                      child: InkWell(
                        onTap: () => _addProduct(p),
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: catColor.withValues(alpha: .1),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(
                                  p.isWeighed
                                      ? Icons.scale
                                      : Icons.shopping_bag_outlined,
                                  color: catColor,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.name,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 2,
                                      children: [
                                        StatusPill(p.category, color: catColor),
                                        Text(
                                          '${p.sku}${p.plu != null ? ' · PLU ${p.plu}' : ''} · ${p.stockDisplay}',
                                          style: TextStyle(
                                            fontSize: 9,
                                            color: Colors.grey.shade500,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (p.packDescription != null)
                                      Text(
                                        p.packDescription!,
                                        style: TextStyle(
                                          fontSize: 9,
                                          color: Colors.grey.shade500,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    Fmt.usd(
                                      _saleType == 'RETAIL'
                                          ? p.retailPrice
                                          : p.wholesalePrice,
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (_saleType == 'WHOLESALE')
                                    Text(
                                      'Retail ${Fmt.usd(p.retailPrice)}',
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: Colors.grey.shade500,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(width: 8),
                              p.isOutOfStock
                                  ? Tooltip(
                                      message: 'Out of stock',
                                      child: Icon(
                                        Icons.block,
                                        color: Colors.grey.shade400,
                                        size: 22,
                                      ),
                                    )
                                  : Icon(
                                      Icons.add_circle,
                                      color: _accent,
                                      size: 24,
                                    ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _cartPanel() {
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          // Cart header
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Current order',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (_cart.isNotEmpty)
                      TextButton.icon(
                        onPressed: _clearCart,
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: AppColors.error,
                        ),
                        label: const Text(
                          'Clear',
                          style: TextStyle(
                            color: AppColors.error,
                            fontSize: 11,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                // Customer picker
                InkWell(
                  onTap: _showCustomerPicker,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.person_outline,
                          size: 16,
                          color: AppColors.muted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _selectedCustomerName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.unfold_more,
                          size: 16,
                          color: AppColors.muted,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                // Sale type toggle
                Row(
                  children: [
                    Expanded(
                      child: _ToggleButton('Retail', _saleType == 'RETAIL', () {
                        setState(() {
                          _saleType = 'RETAIL';
                          for (final c in _cart) {
                            c.unitPrice = c.product.retailPrice;
                          }
                        });
                      }, AppColors.primary),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ToggleButton(
                        'Wholesale',
                        _saleType == 'WHOLESALE',
                        () {
                          setState(() {
                            _saleType = 'WHOLESALE';
                            for (final c in _cart) {
                              c.unitPrice = c.product.wholesalePrice;
                            }
                          });
                        },
                        const Color(0xFF6366F1),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Cart items
          Expanded(
            child: _cart.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.shopping_cart_outlined,
                          size: 42,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Cart is empty',
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap products to add them',
                          style: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 4,
                    ),
                    itemCount: _cart.length,
                    separatorBuilder: (_, index) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final item = _cart[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.product.name,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${item.product.unit}${item.product.isWeighed ? '' : ''} · ${Fmt.usd(item.unitPrice)} each',
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: Colors.grey.shade500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Quantity controls
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    onTap: () => _changeQuantity(
                                      item,
                                      -item.quantityStep,
                                    ),
                                    child: const Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Icon(Icons.remove, size: 16),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    child: Text(
                                      Fmt.qty(
                                        item.quantity,
                                        isWeighed: item.product.isWeighed,
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () => _changeQuantity(
                                      item,
                                      item.quantityStep,
                                    ),
                                    child: const Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Icon(Icons.add, size: 16),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 65,
                              child: Text(
                                Fmt.usd(item.lineTotal),
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            InkWell(
                              onTap: () => _removeItem(item),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Icon(
                                  Icons.close,
                                  size: 14,
                                  color: AppColors.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          // ─── Totals and checkout ───────────────────
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.borderLight)),
            ),
            child: Column(
              children: [
                _TotalRow('Subtotal', Fmt.usd(_subtotal)),
                if (_discountPercent > 0 || _discountAmount > 0)
                  _TotalRow(
                    'Discount (${_discountPercent.toStringAsFixed(1)}%)',
                    '-${Fmt.usd(_discountAmount)}',
                    color: AppColors.error,
                  ),
                if (_tax > 0) _TotalRow('Tax', Fmt.usd(_tax)),
                const Divider(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      Fmt.usd(_totalUSD),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                if (_totalZWG != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'ZWG ${Fmt.zwg(_totalZWG!).replaceAll('ZWG ', '')}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                // Action buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _cart.isNotEmpty ? _holdSale : null,
                        icon: Badge(
                          label: Text('${_heldSales.length}'),
                          isLabelVisible: _heldSales.isNotEmpty,
                          child: const Icon(
                            Icons.pause_circle_outline,
                            size: 16,
                          ),
                        ),
                        label: const Text(
                          'Hold',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _showDiscountDialog,
                        icon: const Icon(Icons.percent, size: 16),
                        label: const Text(
                          'Discount',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: _accent),
                    onPressed: _cart.isEmpty ? null : _showCheckout,
                    icon: const Icon(Icons.lock_outline, size: 18),
                    label: Text(
                      'Checkout ${Fmt.usd(_totalUSD)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToggleButton extends StatelessWidget {
  const _ToggleButton(this.label, this.selected, this.onTap, this.color);
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: selected ? color.withValues(alpha: .1) : AppColors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: selected ? color : AppColors.border),
      ),
      child: Center(
        child: Text(
          label,
          style: TextStyle(
            color: selected ? color : AppColors.muted,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ),
  );
}

class _TotalRow extends StatelessWidget {
  const _TotalRow(this.label, this.value, {this.color});
  final String label, value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    ),
  );
}

// ─── POS Header ────────────────────────────────────────────
class _PosHeader extends StatefulWidget {
  const _PosHeader({
    required this.department,
    required this.deptLabel,
    required this.accent,
    required this.isAdmin,
    this.onSwitchDept,
    this.onAdmin,
    required this.onLogout,
    required this.heldCount,
    required this.onHeldSales,
  });
  final String department, deptLabel;
  final Color accent;
  final bool isAdmin;
  final VoidCallback? onSwitchDept, onAdmin;
  final VoidCallback onLogout;
  final int heldCount;
  final VoidCallback onHeldSales;

  @override
  State<_PosHeader> createState() => _PosHeaderState();
}

class _PosHeaderState extends State<_PosHeader> {
  String _time = '';

  @override
  void initState() {
    super.initState();
    _updateTime();
  }

  void _updateTime() {
    if (!mounted) return;
    setState(() => _time = Fmt.time(DateTime.now()));
    Future.delayed(const Duration(seconds: 30), _updateTime);
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 600;

    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: widget.accent,
        boxShadow: [
          BoxShadow(color: widget.accent.withValues(alpha: .2), blurRadius: 6),
        ],
      ),
      child: Row(
        children: [
          Badge(
            isLabelVisible: widget.heldCount > 0,
            label: Text('${widget.heldCount}'),
            child: IconButton(
              onPressed: widget.onHeldSales,
              icon: const Icon(
                Icons.storefront_rounded,
                color: Colors.white,
                size: 22,
              ),
              tooltip: 'View held sales',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 40),
            ),
          ),
          if (!narrow) ...[
            const SizedBox(width: 10),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Prime Choice',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  widget.deptLabel,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .7),
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _time,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          if (widget.isAdmin && widget.onSwitchDept != null) ...[
            const SizedBox(width: 10),
            TextButton.icon(
              onPressed: widget.onSwitchDept,
              icon: const Icon(Icons.swap_horiz, color: Colors.white, size: 16),
              label: Text(
                widget.department == 'GROCERY'
                    ? 'Switch to Butchery'
                    : 'Switch to Grocery',
                style: const TextStyle(color: Colors.white, fontSize: 10),
              ),
            ),
          ],
          const Spacer(),
          if (!narrow) ...[
            Text(
              '${DummyData.currentUser.fullName} · ${widget.department == "GROCERY" ? "TILL-01" : "TILL-02"}',
              style: TextStyle(
                color: Colors.white.withValues(alpha: .8),
                fontSize: 11,
              ),
            ),
            const SizedBox(width: 12),
          ],
          if (widget.onAdmin != null)
            IconButton(
              onPressed: widget.onAdmin,
              icon: const Icon(
                Icons.dashboard_outlined,
                color: Colors.white,
                size: 20,
              ),
              tooltip: 'Back to admin',
            ),
          IconButton(
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout, color: Colors.white, size: 20),
            tooltip: 'Sign out',
          ),
        ],
      ),
    );
  }
}

// ─── Payment Dialog ────────────────────────────────────────
class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({
    required this.totalUSD,
    this.totalZWG,
    this.exchangeRate,
    required this.customerName,
    this.customerId,
    required this.department,
    required this.accent,
    required this.onComplete,
  });
  final double totalUSD;
  final double? totalZWG, exchangeRate;
  final String customerName;
  final String? customerId;
  final String department;
  final Color accent;
  final Future<void> Function(String method, double tendered, double change)
  onComplete;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  String _method = 'Cash USD';
  late TextEditingController _tendered;
  bool _processing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tendered = TextEditingController(text: widget.totalUSD.toStringAsFixed(2));
  }

  double get _due => _method == 'Cash ZWG'
      ? (widget.totalZWG ?? widget.totalUSD)
      : widget.totalUSD;
  String get _currency => _method == 'Cash ZWG' ? 'ZWG' : 'USD';

  double get _tenderedValue => double.tryParse(_tendered.text) ?? 0;
  double get _change => (_tenderedValue - _due).clamp(0, double.infinity);
  bool get _isCash => _method == 'Cash USD' || _method == 'Cash ZWG';
  bool get _isCredit => _method == 'Credit';

  bool get _canPay {
    if (_processing) return false;
    if (_isCash) return _tenderedValue >= _due;
    if (_isCredit) {
      if (widget.customerId == null) return false;
      final customer = DummyData.customers
          .where((c) => c.id == widget.customerId)
          .firstOrNull;
      if (customer == null) return false;
      return (customer.outstandingBalance + widget.totalUSD) <=
          customer.creditLimit;
    }
    return true;
  }

  String? get _creditError {
    if (!_isCredit) return null;
    if (widget.customerId == null ||
        widget.customerName == 'Walk-in Customer') {
      return 'Credit requires a registered customer';
    }
    final customer = DummyData.customers
        .where((c) => c.id == widget.customerId)
        .firstOrNull;
    if (customer == null) return 'Customer not found';
    if ((customer.outstandingBalance + widget.totalUSD) >
        customer.creditLimit) {
      return 'Would exceed credit limit of ${Fmt.usd(customer.creditLimit)}';
    }
    return null;
  }

  void _pay() async {
    if (!_canPay) return;
    setState(() => _processing = true);
    try {
      await widget.onComplete(_method, _tenderedValue, _change);
    } catch (e) {
      if (mounted) {
        setState(() {
          _processing = false;
          _error = 'Payment could not be completed.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final methods = [
      ('Cash USD', Icons.payments_outlined, AppColors.primary),
      if (widget.exchangeRate != null)
        ('Cash ZWG', Icons.currency_exchange, AppColors.warning),
      ('EcoCash', Icons.phone_android, const Color(0xFF0EA5E9)),
      ('Card/Swipe', Icons.credit_card, const Color(0xFF6366F1)),
      ('Credit', Icons.account_balance, const Color(0xFFF97316)),
    ];

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.payment, color: widget.accent, size: 24),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Complete Payment',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                // Amount due
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: widget.accent.withValues(alpha: .05),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: widget.accent.withValues(alpha: .2),
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'AMOUNT DUE',
                        style: TextStyle(
                          color: widget.accent,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _method == 'Cash ZWG'
                            ? 'ZWG ${widget.totalZWG?.toStringAsFixed(2) ?? widget.totalUSD.toStringAsFixed(2)}'
                            : Fmt.usd(widget.totalUSD),
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                          color: widget.accent,
                        ),
                      ),
                      if (_method == 'Cash ZWG' && widget.exchangeRate != null)
                        Text(
                          '1 USD = ${widget.exchangeRate!.toStringAsFixed(2)} ZWG',
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Payment method selection
                const Text(
                  'PAYMENT METHOD',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: methods
                      .map(
                        (m) => ChoiceChip(
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                m.$2,
                                size: 14,
                                color: _method == m.$1 ? Colors.white : m.$3,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                m.$1,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: _method == m.$1
                                      ? Colors.white
                                      : AppColors.ink,
                                ),
                              ),
                            ],
                          ),
                          selected: _method == m.$1,
                          selectedColor: m.$3,
                          onSelected: (_) => setState(() {
                            _method = m.$1;
                            _tendered.text = _due.toStringAsFixed(2);
                          }),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 20),

                // Tendered amount (cash only)
                if (_isCash) ...[
                  const Text(
                    'TENDERED AMOUNT',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _tendered,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      prefixText: '$_currency ',
                      prefixStyle: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  if (_tenderedValue >= _due)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: .05),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Change',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '$_currency ${_change.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Text(
                      'Insufficient amount',
                      style: TextStyle(color: AppColors.error, fontSize: 11),
                    ),
                  const SizedBox(height: 10),
                ],

                // Credit error
                if (_creditError != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: .08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.warning_amber,
                          color: AppColors.error,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _creditError!,
                            style: const TextStyle(
                              color: AppColors.error,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.accent,
                    ),
                    onPressed: _canPay ? _pay : null,
                    icon: _processing
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_circle_outline, size: 20),
                    label: Text(
                      _processing ? 'Processing...' : 'Complete Sale',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Customer Picker Dialog ────────────────────────────────
class _CustomerPickerDialog extends StatefulWidget {
  const _CustomerPickerDialog({required this.onSelect});
  final void Function(String? id, String name) onSelect;

  @override
  State<_CustomerPickerDialog> createState() => _CustomerPickerDialogState();
}

class _CustomerPickerDialogState extends State<_CustomerPickerDialog> {
  String _query = '';

  List<Customer> get _filtered {
    if (_query.isEmpty) {
      return DummyData.customers.where((c) => c.isActive).take(8).toList();
    }
    final q = _query.toLowerCase();
    return DummyData.customers
        .where(
          (c) =>
              c.isActive &&
              (c.name.toLowerCase().contains(q) ||
                  (c.phone?.toLowerCase().contains(q) ?? false) ||
                  (c.email?.toLowerCase().contains(q) ?? false)),
        )
        .take(8)
        .toList();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text(
      'Select Customer',
      style: TextStyle(fontWeight: FontWeight.w900),
    ),
    content: SizedBox(
      width: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(
              isDense: true,
              prefixIcon: Icon(Icons.search, size: 20),
              hintText: 'Search by name, phone, or email',
            ),
          ),
          const SizedBox(height: 12),
          // Walk-in option
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppColors.background,
              child: Icon(Icons.person_outline, color: AppColors.muted),
            ),
            title: const Text(
              'Walk-in Customer',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            onTap: () => widget.onSelect(null, 'Walk-in Customer'),
          ),
          const Divider(),
          ..._filtered.map(
            (c) => ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: .1),
                child: Text(
                  c.name.substring(0, 1),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              title: Text(
                c.name,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                '${c.phone ?? '—'} · ${c.type}',
                style: const TextStyle(fontSize: 10),
              ),
              trailing: c.outstandingBalance > 0
                  ? Text(
                      Fmt.usd(c.outstandingBalance),
                      style: const TextStyle(
                        color: AppColors.warning,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : null,
              onTap: () => widget.onSelect(c.id, c.name),
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () async {
              final result = await showFormDialog(
                context,
                'Quick Add Customer',
                ['Full name', 'Phone', 'Email'],
              );
              if (result != null && result['Full name']?.isNotEmpty == true) {
                widget.onSelect(null, result['Full name']!);
              }
            },
            icon: const Icon(Icons.add, size: 16),
            label: const Text(
              'Quick add customer',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    ),
  );
}
