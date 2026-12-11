import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../core/api_service.dart';
import '../widgets/shared.dart';
import 'admin_shell.dart';

(DateTime, DateTime) _periodBounds(String period, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  return switch (period) {
    'Today' => (today, today.add(const Duration(days: 1))),
    'Yesterday' => (today.subtract(const Duration(days: 1)), today),
    'This month' => (
        DateTime(now.year, now.month),
        DateTime(now.year, now.month + 1),
      ),
    _ => (
        today.subtract(Duration(days: now.weekday - 1)),
        today.add(Duration(days: 8 - now.weekday)),
      ),
  };
}

bool _isInPeriod(DateTime value, String period, DateTime now) {
  final bounds = _periodBounds(period, now);
  return !value.isBefore(bounds.$1) && value.isBefore(bounds.$2);
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.openPos,
    this.onNavigate,
  });

  final VoidCallback openPos;
  final ValueChanged<NavSection>? onNavigate;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _period = 'This week';
  String _department = 'All';
  BusinessOverview? _overview;
  bool _overviewLoading = true;
  String? _overviewError;
  int _overviewRequest = 0;

  static const _periods = ['Today', 'Yesterday', 'This week', 'This month'];

  @override
  void initState() {
    super.initState();
    _loadOverview();
  }

  Future<void> _loadOverview() async {
    final request = ++_overviewRequest;
    setState(() {
      _overviewLoading = true;
      _overviewError = null;
      _overview = null;
    });
    try {
      final result = await ApiService.instance.fetchBusinessOverview(
        period: _period,
        department: _department,
      );
      if (!mounted || request != _overviewRequest) return;
      setState(() => _overview = result);
    } on ApiException catch (error) {
      if (!mounted || request != _overviewRequest) return;
      setState(() => _overviewError = error.message);
    } finally {
      if (mounted && request == _overviewRequest) {
        setState(() => _overviewLoading = false);
      }
    }
  }

  List<Sale> get _scopedSales {
    final now = DateTime.now();
    return DummyData.sales.where((s) {
      if (s.status != 'completed') return false;
      if (_department != 'All' && s.department != _department) return false;
      return _isInPeriod(s.dateTime.toLocal(), _period, now);
    }).toList();
  }

  List<Product> get _scopedProducts {
    return DummyData.products.where((p) {
      if (_department != 'All' && p.department != _department) return false;
      return true;
    }).toList();
  }

  double get _netSales => _overview?.netSales ?? 0;
  int get _txCount => _overview?.transactions ?? 0;

  double get _grossProfit => _overview?.grossProfit ?? 0;
  double get _grossMargin => _overview?.grossMargin ?? 0;
  int get _lowStockCount => _overview?.stockAlerts ?? 0;

  List<_TopSeller> get _topSellers {
    return (_overview?.topSellers ?? const [])
        .map((item) => _TopSeller(
              name: item.name, unit: item.unit,
              quantity: item.quantity, revenue: item.revenue,
            ))
        .toList();
  }
  double get _expensesTotal => _overview?.operatingExpenses ?? 0;
  double get _outstandingCredit => _overview?.customerCredit ?? 0;

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final mobile = AppBreakpoints.isMobile(context);
    final pad = mobile ? AppSpacing.lg : AppSpacing.xxl;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(pad, pad, pad, AppSpacing.xxxl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ─── Header ──────────────────────────────────
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_greeting()}, ${DummyData.currentUser.firstName}',
                          style: AppText.pageTitle.copyWith(fontSize: mobile ? 22 : 26),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${Fmt.date(DateTime.now())} · $_period performance',
                          style: AppText.bodyMuted,
                        ),
                      ],
                    ),
                  ),
                  if (!mobile)
                    ElevatedButton.icon(
                      onPressed: widget.openPos,
                      icon: const Icon(Icons.point_of_sale_rounded, size: 18),
                      label: const Text('New sale'),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // ─── Compact Period & Department Filters ───────
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ..._periods.map((p) {
                      final active = _period == p;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            p,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: active ? Colors.white : AppColors.ink,
                            ),
                          ),
                          selected: active,
                          backgroundColor: Colors.white,
                          selectedColor: AppColors.primary,
                          side: BorderSide(color: active ? AppColors.primary : AppColors.border),
                          onSelected: (_) {
                            setState(() => _period = p);
                            _loadOverview();
                          },
                        ),
                      );
                    }),
                    const SizedBox(width: 8),
                    Container(
                      height: 24,
                      width: 1,
                      color: AppColors.border,
                    ),
                    const SizedBox(width: 12),
                    ...[('All', 'All depts'), ('GROCERY', 'Grocery'), ('BUTCHERY', 'Butchery')].map((d) {
                      final active = _department == d.$1;
                      final color = d.$1 == 'BUTCHERY' ? AppColors.butchery : AppColors.primary;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            d.$2,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: active ? Colors.white : AppColors.ink,
                            ),
                          ),
                          selected: active,
                          backgroundColor: Colors.white,
                          selectedColor: color,
                          side: BorderSide(color: active ? color : AppColors.border),
                          onSelected: (_) {
                            setState(() => _department = d.$1);
                            _loadOverview();
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // ─── Responsive 2-Col / 4-Col KPI Grid ─────────
              if (_overviewLoading) ...[
                const LinearProgressIndicator(minHeight: 2),
                const SizedBox(height: AppSpacing.sm),
              ],
              if (_overviewError != null) ...[
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.cloud_off_outlined),
                    title: const Text('Could not load database totals'),
                    subtitle: Text(_overviewError!),
                    trailing: TextButton(
                      onPressed: _loadOverview,
                      child: const Text('Retry'),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              ResponsiveKpiGrid(
                mobileColumns: 2,
                tabletColumns: 3,
                desktopColumns: 3,
                cards: [
                  KpiCard(
                    label: 'Net sales',
                    value: Fmt.usd(_netSales),
                    trend: _txCount == 0 ? null : _period,
                    icon: Icons.payments_outlined,
                    color: AppColors.success,
                    onTap: () => widget.onNavigate?.call(NavSection.sales),
                  ),
                  KpiCard(
                    label: 'Transactions',
                    value: '$_txCount',
                    trend: _period,
                    icon: Icons.receipt_long_outlined,
                    color: AppColors.info,
                    onTap: () => widget.onNavigate?.call(NavSection.sales),
                  ),
                  KpiCard(
                    label: 'Gross profit',
                    value: Fmt.usd(_grossProfit),
                    trend: Fmt.percent(_grossMargin),
                    icon: Icons.trending_up_rounded,
                    color: const Color(0xFF7C3AED),
                  ),
                  KpiCard(
                    label: 'Stock alerts',
                    value: '$_lowStockCount items',
                    trend: _lowStockCount > 0 ? 'Attention' : 'Healthy',
                    icon: Icons.inventory_2_outlined,
                    color: _lowStockCount > 0 ? AppColors.warning : AppColors.success,
                    onTap: () => widget.onNavigate?.call(NavSection.inventory),
                  ),
                  KpiCard(
                    label: 'Operating expenses',
                    value: Fmt.usd(_expensesTotal),
                    icon: Icons.account_balance_wallet_outlined,
                    color: AppColors.butchery,
                    onTap: () => widget.onNavigate?.call(NavSection.expenses),
                  ),
                  KpiCard(
                    label: 'Customer credit',
                    value: Fmt.usd(_outstandingCredit),
                    icon: Icons.people_outline,
                    color: AppColors.error,
                    onTap: () => widget.onNavigate?.call(NavSection.customers),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // ─── Quick Actions ─────────────────────────────
              _QuickActionsBar(
                onNewSale: widget.openPos,
                onNavigate: widget.onNavigate,
              ),
              const SizedBox(height: AppSpacing.lg),

              // ─── Charts Section ────────────────────────────
              LayoutBuilder(
                builder: (context, box) {
                  if (box.maxWidth >= 840) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: _WeeklySalesChart(period: _period, department: _department)),
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(flex: 2, child: _DepartmentAndPaymentCard(sales: _scopedSales)),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      _WeeklySalesChart(period: _period, department: _department),
                      const SizedBox(height: AppSpacing.lg),
                      _DepartmentAndPaymentCard(sales: _scopedSales),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.lg),

              // ─── Stock Alerts & Recent Transactions ─────────
              _TopSellingGoodsCard(
                goods: _topSellers,
                period: _period,
                onViewSales: () => widget.onNavigate?.call(NavSection.sales),
              ),
              const SizedBox(height: AppSpacing.lg),

              LayoutBuilder(
                builder: (context, box) {
                  if (box.maxWidth >= 840) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _StockAlertsCard(
                            products: _scopedProducts,
                            onViewAll: () => widget.onNavigate?.call(NavSection.inventory),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(
                          child: _RecentTransactionsCard(
                            sales: _scopedSales,
                            onViewAll: () => widget.onNavigate?.call(NavSection.sales),
                          ),
                        ),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      _StockAlertsCard(
                        products: _scopedProducts,
                        onViewAll: () => widget.onNavigate?.call(NavSection.inventory),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      _RecentTransactionsCard(
                        sales: _scopedSales,
                        onViewAll: () => widget.onNavigate?.call(NavSection.sales),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopSeller {
  const _TopSeller({
    required this.name,
    required this.unit,
    required this.quantity,
    required this.revenue,
  });

  final String name;
  final String unit;
  final double quantity;
  final double revenue;
}

class _TopSellingGoodsCard extends StatelessWidget {
  const _TopSellingGoodsCard({
    required this.goods,
    required this.period,
    required this.onViewSales,
  });

  final List<_TopSeller> goods;
  final String period;
  final VoidCallback onViewSales;

  @override
  Widget build(BuildContext context) {
    final highestQuantity = goods.isEmpty ? 1.0 : goods.first.quantity;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(Icons.local_fire_department_outlined, color: AppColors.primary, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Top-selling goods', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      Text('Highest demand for $period', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                ),
                TextButton(onPressed: onViewSales, child: const Text('View sales')),
              ],
            ),
            const SizedBox(height: 10),
            if (goods.isEmpty)
              const EmptyState(icon: Icons.bar_chart_rounded, title: 'No goods sold in this period')
            else
              ...goods.indexed.map((entry) {
                final rank = entry.$1 + 1;
                final item = entry.$2;
                final unit = item.unit.trim().isEmpty ? 'units' : item.unit;
                return Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.borderLight))),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: rank == 1 ? AppColors.warning.withValues(alpha: 0.16) : AppColors.backgroundAlt,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text('#$rank', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: rank == 1 ? AppColors.warning : AppColors.muted)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text(item.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
                                Text(Fmt.usd(item.revenue), style: AppText.money),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: item.quantity / highestQuantity,
                                      minHeight: 5,
                                      color: AppColors.primary,
                                      backgroundColor: AppColors.backgroundAlt,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text('${Fmt.qty(item.quantity)} $unit sold', style: const TextStyle(fontSize: 11, color: AppColors.muted, fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _QuickActionsBar extends StatelessWidget {
  const _QuickActionsBar({required this.onNewSale, this.onNavigate});
  final VoidCallback onNewSale;
  final ValueChanged<NavSection>? onNavigate;

  @override
  Widget build(BuildContext context) {
    final actions = [
      ('New Sale', Icons.point_of_sale_rounded, AppColors.primary, onNewSale),
      ('Add Product', Icons.add_box_outlined, AppColors.info, () => onNavigate?.call(NavSection.products)),
      ('Receive Stock', Icons.local_shipping_outlined, const Color(0xFF0D9488), () => onNavigate?.call(NavSection.operations)),
      ('Record Expense', Icons.receipt_outlined, AppColors.butchery, () => onNavigate?.call(NavSection.expenses)),
      ('View Reports', Icons.bar_chart_rounded, const Color(0xFF7C3AED), () => onNavigate?.call(NavSection.reports)),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: actions.map((a) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            onPressed: a.$4,
            icon: Icon(a.$2, size: 16, color: a.$3),
            label: Text(a.$1, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        )).toList(),
      ),
    );
  }
}

class _WeeklySalesChart extends StatefulWidget {
  const _WeeklySalesChart({required this.period, required this.department});
  final String period;
  final String department;

  @override
  State<_WeeklySalesChart> createState() => _WeeklySalesChartState();
}

class _WeeklySalesChartState extends State<_WeeklySalesChart> {
  int _selectedIdx = 0;

  @override
  void initState() {
    super.initState();
    _selectedIdx = _data().active;
  }

  ({List<String> labels, List<double> grocery, List<double> butchery, int active}) _data() {
    final now = DateTime.now();
    late final List<String> labels;
    late final DateTime start;
    late final int bucketCount;
    late final int Function(DateTime) bucketFor;
    late final int active;
    if (widget.period == 'Today' || widget.period == 'Yesterday') {
      start = _periodBounds(widget.period, now).$1;
      labels = const ['00', '04', '08', '12', '16', '20'];
      bucketCount = 6;
      bucketFor = (date) => date.difference(start).inHours ~/ 4;
      active = widget.period == 'Today' ? now.hour ~/ 4 : 5;
    } else if (widget.period == 'This month') {
      start = DateTime(now.year, now.month);
      labels = const ['W1', 'W2', 'W3', 'W4', 'W5'];
      bucketCount = 5;
      bucketFor = (date) => (date.day - 1) ~/ 7;
      active = ((now.day - 1) ~/ 7).clamp(0, 4).toInt();
    } else {
      start = _periodBounds(widget.period, now).$1;
      labels = const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      bucketCount = 7;
      bucketFor = (date) => DateTime(date.year, date.month, date.day).difference(start).inDays;
      active = now.weekday - 1;
    }
    final bounds = _periodBounds(widget.period, now);
    final grocery = List<double>.filled(bucketCount, 0);
    final butchery = List<double>.filled(bucketCount, 0);
    for (final sale in DummyData.sales) {
      final date = sale.dateTime.toLocal();
      if (sale.status != 'completed' || date.isBefore(bounds.$1) || !date.isBefore(bounds.$2)) continue;
      if (widget.department != 'All' && sale.department != widget.department) continue;
      final index = bucketFor(date);
      if (index < 0 || index >= bucketCount) continue;
      if (sale.department == 'GROCERY') grocery[index] += sale.total;
      if (sale.department == 'BUTCHERY') butchery[index] += sale.total;
    }
    return (labels: labels, grocery: grocery, butchery: butchery, active: active);
  }

  @override
  void didUpdateWidget(covariant _WeeklySalesChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period || oldWidget.department != widget.department) {
      _selectedIdx = _data().active;
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data();
    final grocery = data.grocery;
    final butchery = data.butchery;
    if (_selectedIdx >= data.labels.length) _selectedIdx = data.active;
    final highest = [...grocery, ...butchery].fold(0.0, (value, item) => item > value ? item : value);
    final maxVal = highest <= 0 ? 1.0 : highest;
    final selectedTotal = grocery[_selectedIdx] + butchery[_selectedIdx];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Sales Trend', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink)),
                      SizedBox(height: 2),
                      Text('Grocery vs Butchery daily revenue', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(Fmt.usd(selectedTotal), style: AppText.cardValue.copyWith(fontSize: 18)),
                    Text('${data.labels[_selectedIdx]} total', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _LegendDot(AppColors.grocery, 'Grocery (${Fmt.usd(grocery[_selectedIdx])})'),
                const SizedBox(width: 16),
                _LegendDot(AppColors.butchery, 'Butchery (${Fmt.usd(butchery[_selectedIdx])})'),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 150,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(data.labels.length, (i) {
                  final gH = (grocery[i] / maxVal) * 118;
                  final bH = (butchery[i] / maxVal) * 118;
                  final active = i == _selectedIdx;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedIdx = i),
                      behavior: HitTestBehavior.opaque,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            width: 22,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(5),
                              border: active ? Border.all(color: AppColors.ink, width: 1.5) : null,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  height: bH,
                                  decoration: BoxDecoration(
                                    color: active ? AppColors.butchery : AppColors.butchery.withValues(alpha: 0.45),
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                                  ),
                                ),
                                Container(
                                  height: gH,
                                  decoration: BoxDecoration(
                                    color: active ? AppColors.grocery : AppColors.grocery.withValues(alpha: 0.45),
                                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(4)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            data.labels[i],
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                              color: active ? AppColors.ink : AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot(this.color, this.label);
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.muted, fontWeight: FontWeight.w500)),
        ],
      );
}

class _DepartmentAndPaymentCard extends StatelessWidget {
  const _DepartmentAndPaymentCard({required this.sales});
  final List<Sale> sales;

  @override
  Widget build(BuildContext context) {
    final grocery = sales.where((s) => s.department == 'GROCERY').fold(0.0, (sum, s) => sum + s.total);
    final butchery = sales.where((s) => s.department == 'BUTCHERY').fold(0.0, (sum, s) => sum + s.total);
    final total = grocery + butchery;
    final gShare = total > 0 ? grocery / total : 0.0;
    final bShare = total > 0 ? butchery / total : 0.0;

    final paymentMap = <String, double>{};
    for (final s in sales) {
      paymentMap[s.paymentMethod] = (paymentMap[s.paymentMethod] ?? 0) + s.total;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Department & Payment Mix', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink)),
            const SizedBox(height: 2),
            const Text('Completed sales distribution', style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 16),
            _ProgressRow('Grocery', Fmt.usd(grocery), gShare, AppColors.grocery),
            const SizedBox(height: 12),
            _ProgressRow('Butchery', Fmt.usd(butchery), bShare, AppColors.butchery),
            const Divider(height: 24),
            const Text('By payment method', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted)),
            const SizedBox(height: 10),
            ...paymentMap.entries.map((e) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(e.key, style: const TextStyle(fontSize: 13, color: AppColors.ink)),
                      Text(Fmt.usd(e.value), style: AppText.money),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow(this.name, this.value, this.share, this.color);
  final String name, value;
  final double share;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Row(
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(width: 6),
              Text('${(share * 100).toStringAsFixed(0)}%', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
              const Spacer(),
              Text(value, style: AppText.money),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: share,
            minHeight: 6,
            color: color,
            backgroundColor: AppColors.backgroundAlt,
            borderRadius: BorderRadius.circular(6),
          ),
        ],
      );
}

class _StockAlertsCard extends StatelessWidget {
  const _StockAlertsCard({required this.products, required this.onViewAll});
  final List<Product> products;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final alerts = products.where((p) => p.isLowStock || p.isOutOfStock).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 18),
                const SizedBox(width: 8),
                const Expanded(child: Text('Low-Stock Alerts', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                TextButton(onPressed: onViewAll, child: const Text('Manage')),
              ],
            ),
            const SizedBox(height: 8),
            if (alerts.isEmpty)
              const EmptyState(icon: Icons.check_circle_outline, title: 'All stock levels healthy')
            else
              ...alerts.take(5).map((p) => Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.borderLight))),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                              Text('${p.sku} · ${p.stockDisplay}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                            ],
                          ),
                        ),
                        StatusBadge(p.statusLabel, color: p.statusColor),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }
}

class _RecentTransactionsCard extends StatelessWidget {
  const _RecentTransactionsCard({required this.sales, required this.onViewAll});
  final List<Sale> sales;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(child: Text('Recent Transactions', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                TextButton(onPressed: onViewAll, child: const Text('View all')),
              ],
            ),
            const SizedBox(height: 8),
            if (sales.isEmpty)
              const EmptyState(icon: Icons.receipt_long_outlined, title: 'No recent transactions')
            else
              ...sales.take(5).map((s) => Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.borderLight))),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: (s.department == 'GROCERY' ? AppColors.grocery : AppColors.butchery).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.receipt_outlined,
                            size: 16,
                            color: s.department == 'GROCERY' ? AppColors.grocery : AppColors.butchery,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${s.receiptNumber} · ${s.customerName}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                              Text('${Fmt.time(s.dateTime)} · ${s.paymentMethod}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                            ],
                          ),
                        ),
                        Text(Fmt.usd(s.total), style: AppText.money),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }
}
