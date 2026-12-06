import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../core/api_service.dart';
import '../widgets/shared.dart';
import 'login_screen.dart';
import 'dashboard_screen.dart';
import 'pos_screen.dart';
import 'products_screen.dart';
import 'inventory_screen.dart';
import 'sales_screen.dart';
import 'customers_screen.dart';
import 'suppliers_screen.dart';
import 'expenses_screen.dart';
import 'operations_screen.dart';
import 'tills_screen.dart';
import 'audit_screen.dart';
import 'reports_screen.dart';

enum NavSection {
  overview,
  pos,
  products,
  inventory,
  sales,
  customers,
  suppliers,
  expenses,
  operations,
  tills,
  audit,
  reports,
}

String navTitle(NavSection s) => const [
      'Overview',
      'Point of sale',
      'Products',
      'Inventory',
      'Sales',
      'Customers',
      'Suppliers',
      'Expenses',
      'Purchases',
      'Tills & shifts',
      'Audit trail',
      'Reports',
    ][s.index];

String navFullName(NavSection s) => const [
      'Business overview',
      'Point of sale',
      'Products',
      'Inventory & stock',
      'Sales & receipts',
      'Customers & credit',
      'Suppliers',
      'Expenses',
      'Purchases & transfers',
      'Tills & shifts',
      'Audit trail',
      'Reports',
    ][s.index];

IconData navIcon(NavSection s) => const [
      Icons.grid_view_rounded,
      Icons.point_of_sale_rounded,
      Icons.inventory_2_outlined,
      Icons.warehouse_outlined,
      Icons.receipt_long_outlined,
      Icons.people_outline,
      Icons.local_shipping_outlined,
      Icons.account_balance_wallet_outlined,
      Icons.swap_horiz_rounded,
      Icons.store_mall_directory_outlined,
      Icons.fact_check_outlined,
      Icons.bar_chart_rounded,
    ][s.index];

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  NavSection _selected = NavSection.overview;
  String _department = 'All departments';
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _syncing = false;

  void _navigate(NavSection s) {
    setState(() => _selected = s);
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.pop(context);
    }
  }

  void _openPos(String dept) {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.pop(context);
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PosScreen(department: dept)),
    );
  }

  Future<void> _logout() async {
    await ApiService.instance.logout();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  Future<void> _changeAdminPassword() async {
    final result = await showFormDialog(
      context,
      'Change Administrator Password',
      ['Current Password', 'New Password', 'Confirm New Password'],
      description: 'You will be signed out after the password is changed.',
      saveLabel: 'Change Password',
    );
    if (result == null) return;
    final current = result['Current Password'] ?? '';
    final password = result['New Password'] ?? '';
    final confirmation = result['Confirm New Password'] ?? '';
    if (current.isEmpty) {
      _showError('Enter your current password.');
      return;
    }
    if (password.length < 10) {
      _showError('The new password must contain at least 10 characters.');
      return;
    }
    if (password != confirmation) {
      _showError('The new passwords do not match.');
      return;
    }
    try {
      await ApiService.instance.changeAdminPassword(
        currentPassword: current,
        newPassword: password,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Password changed. Sign in with your new password.'),
        backgroundColor: AppColors.primary,
      ));
      await _logout();
    } on ApiException catch (error) {
      _showError(error.message);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: AppColors.error,
    ));
  }

  Future<void> _syncNow() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final result = await ApiService.instance.syncNow();
      await ApiService.instance.refreshBusinessData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${result['detail'] ?? 'Synchronization completed.'} ${result['synced'] ?? 0} records uploaded.'),
        backgroundColor: AppColors.primary,
      ));
    } on ApiException catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message), backgroundColor: AppColors.error));
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  void _openExchangeRateSheet() {
    final current = DummyData.exchangeRate ?? 36.50;
    final controller = TextEditingController(text: current.toStringAsFixed(2));
    String? error;

    showAppSheetOrDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> save() async {
            final parsed = double.tryParse(controller.text.trim());
            if (parsed == null || parsed <= 0) {
              setSheetState(() => error = 'Enter a valid exchange rate greater than 0.');
              return;
            }
            try {
              await ApiService.instance.updateExchangeRate(parsed);
            } on ApiException catch (apiError) {
              setSheetState(() => error = apiError.message);
              return;
            }
            if (!mounted || !ctx.mounted) return;
            setState(() {});
            Navigator.pop(ctx);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('USD / ZWG rate updated to 1 USD = ${parsed.toStringAsFixed(2)} ZWG'),
                backgroundColor: AppColors.primary,
              ),
            );
          }

          final body = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Current active rate', style: AppText.bodyMuted),
                    Text(
                      '1 USD = ${current.toStringAsFixed(2)} ZWG',
                      style: AppText.money.copyWith(color: AppColors.primary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'New ZWG rate per 1 USD',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.ink),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  prefixText: 'ZWG ',
                  errorText: error,
                  hintText: 'e.g. 36.50',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Effective immediately (${Fmt.dateTime(DateTime.now())}) across all open tills.',
                style: const TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            ],
          );

          if (AppBreakpoints.isMobile(ctx)) {
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.currency_exchange, color: AppColors.warning, size: 20),
                          const SizedBox(width: 10),
                          const Expanded(child: Text('USD / ZWG Exchange Rate', style: AppText.sectionTitle)),
                          IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Flexible(child: SingleChildScrollView(child: body)),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              onPressed: save,
                              child: const Text('Save Rate'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.currency_exchange, color: AppColors.warning, size: 20),
                SizedBox(width: 10),
                Text('USD / ZWG Exchange Rate', style: AppText.sectionTitle),
              ],
            ),
            content: SizedBox(width: 400, child: body),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(onPressed: save, child: const Text('Save Rate')),
            ],
          );
        },
      ),
    );
  }

  void _openMoreSheet() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text('More Modules', style: AppText.sectionTitle),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _TillButton('Grocery Till', AppColors.primary, () {
                      Navigator.pop(ctx);
                      _openPos('GROCERY');
                    }),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _TillButton('Butchery Till', AppColors.butchery, () {
                      Navigator.pop(ctx);
                      _openPos('BUTCHERY');
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  NavSection.products,
                  NavSection.customers,
                  NavSection.suppliers,
                  NavSection.expenses,
                  NavSection.operations,
                  NavSection.tills,
                  NavSection.audit,
                ].map((s) {
                  final active = _selected == s;
                  return SizedBox(
                    width: (MediaQuery.sizeOf(ctx).width - 48) / 2,
                    child: ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(
                          color: active ? AppColors.primary : AppColors.border,
                        ),
                      ),
                      tileColor: active ? AppColors.lightGreenBg : Colors.white,
                      leading: Icon(
                        navIcon(s),
                        size: 18,
                        color: active ? AppColors.primary : AppColors.ink,
                      ),
                      title: Text(
                        navTitle(s),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                          color: active ? AppColors.primary : AppColors.ink,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _navigate(s);
                      },
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  int get _mobileNavIndex => switch (_selected) {
        NavSection.overview => 0,
        NavSection.sales => 1,
        NavSection.inventory => 2,
        NavSection.reports => 3,
        _ => 4,
      };

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final desktop = w >= AppBreakpoints.tablet;
    final mobile = w < AppBreakpoints.mobile;

    final page = switch (_selected) {
      NavSection.overview => DashboardScreen(
          openPos: () => _openPos('GROCERY'),
          onNavigate: (s) => _navigate(s),
        ),
      NavSection.pos => const PosScreen(department: 'GROCERY', embedded: true),
      NavSection.products => const ProductsScreen(),
      NavSection.inventory => const InventoryScreen(),
      NavSection.sales => const SalesScreen(),
      NavSection.customers => const CustomersScreen(),
      NavSection.suppliers => const SuppliersScreen(),
      NavSection.expenses => const ExpensesScreen(),
      NavSection.operations => const OperationsScreen(),
      NavSection.tills => const TillsScreen(),
      NavSection.audit => const AuditScreen(),
      NavSection.reports => const ReportsScreen(),
    };

    return Scaffold(
      key: _scaffoldKey,
      drawer: desktop
          ? null
          : Drawer(
              child: SafeArea(
                child: _Sidebar(
                  selected: _selected,
                  onSelect: _navigate,
                  onOpenPos: _openPos,
                  onLogout: _logout,
                  showClose: true,
                ),
              ),
            ),
      bottomNavigationBar: mobile && _selected != NavSection.pos
          ? NavigationBar(
              selectedIndex: _mobileNavIndex,
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              indicatorColor: AppColors.lightGreenBg,
              height: 64,
              onDestinationSelected: (idx) {
                switch (idx) {
                  case 0:
                    _navigate(NavSection.overview);
                  case 1:
                    _navigate(NavSection.sales);
                  case 2:
                    _navigate(NavSection.inventory);
                  case 3:
                    _navigate(NavSection.reports);
                  case 4:
                    _openMoreSheet();
                }
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.grid_view_outlined),
                  selectedIcon: Icon(Icons.grid_view_rounded, color: AppColors.primary),
                  label: 'Overview',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(Icons.receipt_long, color: AppColors.primary),
                  label: 'Sales',
                ),
                NavigationDestination(
                  icon: Icon(Icons.warehouse_outlined),
                  selectedIcon: Icon(Icons.warehouse, color: AppColors.primary),
                  label: 'Stock',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bar_chart_outlined),
                  selectedIcon: Icon(Icons.bar_chart_rounded, color: AppColors.primary),
                  label: 'Reports',
                ),
                NavigationDestination(
                  icon: Icon(Icons.apps_outlined),
                  selectedIcon: Icon(Icons.apps_rounded, color: AppColors.primary),
                  label: 'More',
                ),
              ],
            )
          : null,
      body: Row(
        children: [
          if (desktop)
            SizedBox(
              width: 248,
              child: _Sidebar(
                selected: _selected,
                onSelect: _navigate,
                onOpenPos: _openPos,
                onLogout: _logout,
              ),
            ),
          Expanded(
            child: Column(
              children: [
                // ─── Compact Safe Header ─────────────────────
                Container(
                  color: Colors.white,
                  child: SafeArea(
                    bottom: false,
                    child: _TopBar(
                      section: _selected,
                      department: _department,
                      onDepartmentChanged: (v) => setState(() => _department = v),
                      desktop: desktop,
                      mobile: mobile,
                      onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
                      onOpenPos: _openPos,
                      onEditRate: _openExchangeRateSheet,
                      onSync: _syncNow,
                      onChangePassword: _changeAdminPassword,
                      syncing: _syncing,
                    ),
                  ),
                ),
                // ─── Subtle Exchange Rate Strip (if configured) ─
                if (DummyData.exchangeRate != null && _selected != NavSection.pos)
                  _CompactExchangeRateBar(
                    rate: DummyData.exchangeRate!,
                    onEdit: _openExchangeRateSheet,
                  ),
                // ─── Page Content ───────────────────────────
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 160),
                    child: KeyedSubtree(
                      key: ValueKey(_selected),
                      child: page,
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

// ─── Top Bar ───────────────────────────────────────────────
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.section,
    required this.department,
    required this.onDepartmentChanged,
    required this.desktop,
    required this.mobile,
    required this.onMenuTap,
    required this.onOpenPos,
    required this.onEditRate,
    required this.onSync,
    required this.onChangePassword,
    required this.syncing,
  });

  final NavSection section;
  final String department;
  final ValueChanged<String> onDepartmentChanged;
  final bool desktop;
  final bool mobile;
  final VoidCallback onMenuTap;
  final ValueChanged<String> onOpenPos;
  final VoidCallback onEditRate;
  final VoidCallback onSync;
  final VoidCallback onChangePassword;
  final bool syncing;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: EdgeInsets.symmetric(horizontal: mobile ? 8 : 20, vertical: 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          if (!desktop)
            IconButton(
              onPressed: onMenuTap,
              icon: const Icon(Icons.menu_rounded, color: AppColors.ink),
              tooltip: 'Open navigation menu',
            ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  mobile ? navTitle(section) : navFullName(section),
                  style: TextStyle(
                    fontSize: mobile ? 17 : 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (desktop)
                  const Text(
                    'Prime Choice · Harare, Zimbabwe',
                    style: TextStyle(color: AppColors.muted, fontSize: 11),
                  ),
              ],
            ),
          ),
          if (!mobile && section != NavSection.pos) ...[
            _QuickTillChip('Grocery', AppColors.primary, () => onOpenPos('GROCERY')),
            const SizedBox(width: 8),
            _QuickTillChip('Butchery', AppColors.butchery, () => onOpenPos('BUTCHERY')),
            const SizedBox(width: 12),
            PopupMenuButton<String>(
              onSelected: onDepartmentChanged,
              itemBuilder: (_) => ['All departments', 'Grocery', 'Butchery']
                  .map((x) => PopupMenuItem(value: x, child: Text(x)))
                  .toList(),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.store_outlined, size: 16, color: AppColors.ink),
                    const SizedBox(width: 6),
                    Text(department, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    const Icon(Icons.expand_more, size: 16),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          if (mobile)
            IconButton(
              onPressed: () => onOpenPos('GROCERY'),
              icon: const Icon(Icons.point_of_sale_rounded, color: AppColors.primary),
              tooltip: 'Open POS Till',
            ),
          if (DummyData.currentUser.isAdmin)
            IconButton(
              onPressed: onChangePassword,
              icon: const Icon(Icons.password_outlined, color: AppColors.ink),
              tooltip: 'Change administrator password',
            ),
          if (DummyData.currentUser.isAdmin)
            IconButton(
              onPressed: syncing ? null : onSync,
              icon: syncing
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_upload_outlined, color: AppColors.primary),
              tooltip: 'Sync offline data to cloud',
            ),
          CircleAvatar(
            radius: 17,
            backgroundColor: AppColors.lightGreenBg,
            child: Text(
              DummyData.currentUser.initials,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

// ─── Compact Exchange Rate Strip ───────────────────────────
class _CompactExchangeRateBar extends StatelessWidget {
  const _CompactExchangeRateBar({required this.rate, required this.onEdit});
  final double rate;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFFFBEB),
      child: InkWell(
        onTap: onEdit,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFFDE68A))),
          ),
          child: Row(
            children: [
              const Icon(Icons.currency_exchange_rounded, size: 14, color: AppColors.warning),
              const SizedBox(width: 8),
              const Text(
                'USD / ZWG',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.ink),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '1 USD = ${rate.toStringAsFixed(2)} ZWG',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.muted,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.edit_outlined, size: 13, color: AppColors.primary),
                  SizedBox(width: 4),
                  Text(
                    'Update',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickTillChip extends StatelessWidget {
  const _QuickTillChip(this.label, this.color, this.onTap);
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.point_of_sale_rounded, color: color, size: 14),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
}

// ─── Dark Green Navigation Drawer / Sidebar ────────────────
class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.selected,
    required this.onSelect,
    required this.onOpenPos,
    required this.onLogout,
    this.showClose = false,
  });

  final NavSection selected;
  final ValueChanged<NavSection> onSelect;
  final ValueChanged<String> onOpenPos;
  final VoidCallback onLogout;
  final bool showClose;

  @override
  Widget build(BuildContext context) => Container(
        color: AppColors.sidebarBg,
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: BrandLogo(height: 36, showText: true, darkText: true),
                ),
                if (showClose)
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: AppColors.sidebarMuted, size: 20),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _TillButton('Grocery Till', AppColors.secondaryGreen, () => onOpenPos('GROCERY'))),
                const SizedBox(width: 8),
                Expanded(child: _TillButton('Butchery Till', AppColors.butchery, () => onOpenPos('BUTCHERY'))),
              ],
            ),
            const SizedBox(height: 18),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _SideTitle('WORKSPACE'),
                    const SizedBox(height: 6),
                    ...NavSection.values.take(5).map((s) => _NavItem(
                          section: s,
                          selected: selected == s,
                          onTap: () => onSelect(s),
                        )),
                    const SizedBox(height: 14),
                    const _SideTitle('MANAGEMENT'),
                    const SizedBox(height: 6),
                    ...NavSection.values.skip(5).map((s) => _NavItem(
                          section: s,
                          selected: selected == s,
                          onTap: () => onSelect(s),
                        )),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: const Color(0xFF21523E),
                    child: Text(
                      DummyData.currentUser.initials,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DummyData.currentUser.fullName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const Text(
                          'Administrator',
                          style: TextStyle(color: AppColors.sidebarMuted, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: onLogout,
                    icon: const Icon(Icons.logout_rounded, color: AppColors.sidebarMuted, size: 18),
                    tooltip: 'Sign out',
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _TillButton extends StatelessWidget {
  const _TillButton(this.label, this.color, this.onTap);
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.point_of_sale_rounded, color: color, size: 14),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );
}

class _SideTitle extends StatelessWidget {
  const _SideTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Text(
          text,
          style: const TextStyle(
            color: AppColors.sidebarMuted,
            fontSize: 10,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.section,
    required this.selected,
    required this.onTap,
  });

  final NavSection section;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: selected ? AppColors.sidebarActive : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  navIcon(section),
                  color: selected ? Colors.white : AppColors.sidebarHover,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    navFullName(section),
                    style: TextStyle(
                      color: selected ? Colors.white : AppColors.sidebarText,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
