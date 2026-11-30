import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../core/api_service.dart';
import '../widgets/shared.dart';

class TillsScreen extends StatefulWidget {
  const TillsScreen({super.key});
  @override
  State<TillsScreen> createState() => _TillsScreenState();
}

class _TillsScreenState extends State<TillsScreen> {
  int _tab = 0;

  void _openShift() async {
    final cashiers = _visibleCashiers;
    if (cashiers.isEmpty) {
      _error('Add an active cashier with a department before opening a shift.');
      return;
    }
    final result = await showFormDialog(
      context,
      'Open Till Register Shift',
      ['Till Register', 'Assigned Cashier', 'Opening Float (USD)'],
      dropdownFields: ['Till Register', 'Assigned Cashier'],
      dropdownOptions: {
        'Till Register': ['TILL-01', 'TILL-02'],
        'Assigned Cashier': cashiers.map((c) => '${c.name} (${c.code})').toList(),
      },
      initial: {'Opening Float (USD)': '100.00'},
      saveLabel: 'Open Shift',
    );

    if (result != null) {
      try {
        final selected = cashiers.firstWhere((c) => '${c.name} (${c.code})' == result['Assigned Cashier']);
        await ApiService.instance.openCashSession(
          tillNumber: result['Till Register']!, cashier: selected,
          openingFloat: double.tryParse(result['Opening Float (USD)'] ?? '') ?? 0,
        );
        if (mounted) setState(() {});
        _success('Shift opened on ${result['Till Register']} for ${selected.name}.');
      } on ApiException catch (e) { _error(e.message); }
    }
  }

  List<CashierOperator> get _visibleCashiers {
    final user = DummyData.currentUser;
    if (user.role == UserRole.cashier) {
      return DummyData.cashiers.where((c) => c.id == user.id).toList();
    }
    if (user.role == UserRole.manager && user.department != null) {
      return DummyData.cashiers.where((c) => c.department == user.department).toList();
    }
    return DummyData.cashiers;
  }

  List<CashSession> get _visibleSessions {
    final user = DummyData.currentUser;
    if (user.role == UserRole.cashier) {
      return DummyData.cashSessions.where((s) => s.operatorId == user.id).toList();
    }
    if (user.role == UserRole.manager && user.department != null) {
      return DummyData.cashSessions.where((s) => s.department == user.department).toList();
    }
    return DummyData.cashSessions;
  }

  void _success(String message) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: AppColors.primary));
  }

  void _error(String message) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: AppColors.error));
  }

  void _closeShift(CashSession s) async {
    final countedController = TextEditingController(text: s.expectedCash.toStringAsFixed(2));
    final notesController = TextEditingController();

    await showAppSheetOrDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) {
          final counted = double.tryParse(countedController.text) ?? 0.0;
          final variance = counted - s.expectedCash;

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
                child: Column(
                  children: [
                    _Row('Cashier', s.operatorName ?? '—'),
                    _Row('Opening Float', Fmt.usd(s.openingFloat)),
                    _Row('Cash Sales', Fmt.usd(s.cashSales)),
                    const Divider(height: 14),
                    _Row('Expected Drawer Cash', Fmt.usd(s.expectedCash), bold: true),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text('Actual Cash Counted (USD)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: countedController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(isDense: true, prefixText: r'$ '),
                onChanged: (_) => setDState(() {}),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Reconciliation Variance', style: AppText.bodyMuted),
                  Text(
                    variance == 0
                        ? r'$0.00 (Balanced)'
                        : (variance > 0 ? '+${Fmt.usd(variance)} (Over)' : '-${Fmt.usd(variance.abs())} (Short)'),
                    style: AppText.money.copyWith(
                      color: variance == 0
                          ? AppColors.success
                          : (variance > 0 ? AppColors.info : AppColors.error),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesController,
                decoration: const InputDecoration(
                  isDense: true,
                  labelText: 'Closing Notes (optional)',
                  hintText: 'Any variance explanation...',
                ),
              ),
            ],
          );

          void confirm() async {
            try {
              await ApiService.instance.closeCashSession(s, counted, notesController.text.trim());
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              if (mounted) setState(() {});
              _success('Closed ${s.tillNumber} with variance ${Fmt.usd(variance)}.');
            } on ApiException catch (e) { _error(e.message); }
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
                          Expanded(child: Text('Close Shift · ${s.tillNumber}', style: AppText.sectionTitle)),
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
                          Expanded(flex: 2, child: ElevatedButton(onPressed: confirm, child: const Text('Reconcile & Close'))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return AlertDialog(
            title: Text('Close & Reconcile · ${s.tillNumber}', style: AppText.sectionTitle),
            content: SizedBox(width: 400, child: body),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(onPressed: confirm, child: const Text('Reconcile & Close')),
            ],
          );
        },
      ),
    );
  }

  void _addCashier() async {
    final result = await showFormDialog(
      context,
      'Add Cashier Operator',
      ['Full Name', 'Phone Number', 'Department', 'Operator ID', 'Login Username', 'Initial Password', 'POS PIN (4-8 digits)'],
      dropdownFields: ['Department'],
      dropdownOptions: {'Department': ['Grocery', 'Butchery']},
      saveLabel: 'Create Cashier',
    );

    if (result != null && result['Full Name']?.isNotEmpty == true) {
      try {
        await ApiService.instance.createCashier(
          fullName: result['Full Name']!, phone: result['Phone Number'] ?? '',
          department: result['Department'] ?? 'Grocery', operatorId: result['Operator ID'] ?? '',
          username: result['Login Username'] ?? '', password: result['Initial Password'] ?? '',
          pin: result['POS PIN (4-8 digits)'] ?? '',
        );
        if (mounted) setState(() {});
        _success('Cashier ${result['Full Name']} was saved to the database.');
      } on ApiException catch (e) { _error(e.message); }
    }
  }

  void _editCashier(CashierOperator cashier) async {
    final result = await showFormDialog(
      context,
      'Edit Cashier Operator',
      ['Full Name', 'Phone Number', 'Department', 'Operator ID', 'Login Username', 'New Password (leave blank to keep)', 'New POS PIN (leave blank to keep)'],
      initial: {
        'Full Name': cashier.name,
        'Phone Number': cashier.phone,
        'Department': cashier.department == 'BUTCHERY' ? 'Butchery' : 'Grocery',
        'Operator ID': cashier.code,
        'Login Username': cashier.username,
      },
      dropdownFields: ['Department'],
      dropdownOptions: {'Department': ['Grocery', 'Butchery']},
      description: 'Leave password and PIN blank to keep the existing credentials.',
      saveLabel: 'Save Cashier',
    );
    if (result == null) return;
    final name = result['Full Name']?.trim() ?? '';
    final username = result['Login Username']?.trim() ?? '';
    final operatorId = result['Operator ID']?.trim() ?? '';
    final password = result['New Password (leave blank to keep)'] ?? '';
    final pin = result['New POS PIN (leave blank to keep)'] ?? '';
    if (name.isEmpty || username.isEmpty || operatorId.isEmpty) {
      _error('Full name, username, and operator ID are required.');
      return;
    }
    if (password.isNotEmpty && password.length < 10) {
      _error('A new password must contain at least 10 characters.');
      return;
    }
    if (pin.isNotEmpty && (!RegExp(r'^\d{4,8}$').hasMatch(pin))) {
      _error('A new POS PIN must contain 4 to 8 digits.');
      return;
    }
    try {
      await ApiService.instance.updateCashier(
        id: cashier.id,
        fullName: name,
        phone: result['Phone Number'] ?? '',
        department: result['Department'] ?? 'Grocery',
        operatorId: operatorId,
        username: username,
        password: password,
        pin: pin,
      );
      if (mounted) setState(() {});
      _success('$name was updated.');
    } on ApiException catch (error) {
      _error(error.message);
    }
  }

  Future<void> _deleteCashier(CashierOperator cashier) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Permanently delete cashier?'),
        content: Text('${cashier.name} will be removed from the database and will immediately lose access. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Cashier'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ApiService.instance.deleteCashier(cashier.id);
      if (mounted) setState(() {});
      _success('${cashier.name} was permanently removed from the database.');
    } on ApiException catch (error) {
      _error(error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mobile = MediaQuery.sizeOf(context).width < 720;

    return ScreenFrame(
      eyebrow: 'Cash Management',
      title: 'Tills & Shifts',
      description: 'Manage active registers, cashier operators, floats and drawer reconciliations.',
      actionLabel: _tab == 1 ? 'Add Cashier' : 'Open Shift',
      actionIcon: _tab == 1 ? Icons.person_add_alt_1_outlined : Icons.lock_open_rounded,
      onAction: _tab == 1 ? _addCashier : _openShift,
      child: Column(
        children: [
          ResponsiveKpiGrid(
            mobileColumns: 2,
            desktopColumns: 4,
            cards: [
              KpiCard(label: 'Active tills', value: '${_visibleSessions.length}', icon: Icons.point_of_sale_outlined, color: AppColors.primary),
              KpiCard(label: 'Open shifts', value: '${_visibleSessions.where((s) => s.isOpen).length}', icon: Icons.lock_open_outlined, color: AppColors.success),
              KpiCard(label: 'Cashiers on duty', value: '${_visibleCashiers.where((c) => c.onDuty).length}', icon: Icons.badge_outlined, color: AppColors.info),
              KpiCard(label: 'Cashiers', value: '${_visibleCashiers.length}', icon: Icons.people_outline, color: AppColors.warning),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          SegmentedTabBar(
            tabs: const ['Till Registers', 'Cashiers', 'Shift History'],
            selectedIndex: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: AppSpacing.md),

          if (_tab == 0) _buildRegisters(mobile),
          if (_tab == 1) _buildCashiers(mobile),
          if (_tab == 2) _buildHistory(mobile),
        ],
      ),
    );
  }

  Widget _buildRegisters(bool mobile) {
    if (!mobile) {
      return DataPanel(
        columns: const ['Till', 'Dept', 'Location', 'Operator', 'Opened', 'Float', 'Cash Sales', 'Expected', 'Status', 'Action'],
        rows: _visibleSessions.map((s) => [
          Text(s.tillNumber, style: const TextStyle(fontWeight: FontWeight.w700)),
          StatusBadge(s.department == 'GROCERY' ? 'Grocery' : 'Butchery', color: s.department == 'GROCERY' ? AppColors.grocery : AppColors.butchery),
          Text(s.locationName),
          Text(s.operatorName ?? '—'),
          Text(Fmt.time(s.openedAt)),
          moneyText(Fmt.usd(s.openingFloat)),
          moneyText(Fmt.usd(s.cashSales)),
          moneyText(Fmt.usd(s.expectedCash)),
          StatusBadge(s.status, color: s.isOpen ? AppColors.success : AppColors.muted),
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 10)),
            onPressed: () => _closeShift(s),
            child: const Text('Close Shift', style: TextStyle(fontSize: 11)),
          ),
        ]).toList(),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _visibleSessions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final s = _visibleSessions[i];
        final deptColor = s.department == 'GROCERY' ? AppColors.grocery : AppColors.butchery;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(s.tillNumber, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    StatusBadge(s.department == 'GROCERY' ? 'Grocery' : 'Butchery', color: deptColor),
                    const Spacer(),
                    StatusBadge(s.status, color: s.isOpen ? AppColors.success : AppColors.muted),
                  ],
                ),
                const SizedBox(height: 6),
                Text('Cashier: ${s.operatorName ?? '—'} · Opened ${Fmt.time(s.openedAt)}', style: AppText.bodyMuted),
                const Divider(height: 18),
                Row(
                  children: [
                    Expanded(child: _MiniStat('Float', Fmt.usd(s.openingFloat))),
                    Expanded(child: _MiniStat('Cash Sales', Fmt.usd(s.cashSales))),
                    Expanded(child: _MiniStat('Expected', Fmt.usd(s.expectedCash), color: AppColors.primary)),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                    onPressed: () => _closeShift(s),
                    child: const Text('Close & Reconcile Shift'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCashiers(bool mobile) {
    if (!mobile) {
      return DataPanel(
        columns: const ['Code', 'Operator', 'Phone', 'Department', 'Assignment', 'Shifts', 'Status', 'Action'],
        rows: _visibleCashiers.map((c) => [
          Text(c.code, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(c.phone),
          Text(c.department),
          Text(c.currentAssignment ?? 'Unassigned'),
          Text('${c.totalShifts}'),
          StatusBadge(c.onDuty ? 'On Duty' : 'Off Duty', color: c.onDuty ? AppColors.success : AppColors.muted),
          Row(mainAxisSize: MainAxisSize.min, children: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 10)),
              onPressed: _openShift,
              child: const Text('Assign', style: TextStyle(fontSize: 11)),
            ),
            if (DummyData.currentUser.isAdmin)
              IconButton(
                tooltip: 'Edit cashier', color: AppColors.primary,
                onPressed: () => _editCashier(c),
                icon: const Icon(Icons.edit_outlined, size: 19),
              ),
            IconButton(
              tooltip: 'Delete cashier', color: AppColors.error,
              onPressed: c.onDuty ? null : () => _deleteCashier(c),
              icon: const Icon(Icons.delete_outline, size: 19),
            ),
          ],
          ),
        ]).toList(),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _visibleCashiers.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final c = _visibleCashiers[i];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.lightGreenBg,
                  child: Text(c.name.substring(0, 1), style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text('${c.code} · ${c.department} · ${c.currentAssignment ?? 'Unassigned'}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                      const SizedBox(height: 2),
                      Text('${c.phone} · ${c.totalShifts} shifts', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                    ],
                  ),
                ),
                StatusBadge(c.onDuty ? 'On Duty' : 'Off Duty', color: c.onDuty ? AppColors.success : AppColors.muted),
                if (DummyData.currentUser.isAdmin)
                  IconButton(
                    tooltip: 'Edit cashier', color: AppColors.primary,
                    onPressed: () => _editCashier(c),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                IconButton(
                  tooltip: 'Delete cashier', color: AppColors.error,
                  onPressed: c.onDuty ? null : () => _deleteCashier(c),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHistory(bool mobile) {
    final databaseShifts = _visibleSessions.where((session) => !session.isOpen).toList();
    return DataPanel(
      columns: const ['Shift', 'Till', 'Department', 'Cashier', 'Opened', 'Expected', 'Counted', 'Variance'],
      rows: databaseShifts.map((session) => [
        Text(session.id, style: const TextStyle(fontWeight: FontWeight.w700)),
        Text(session.tillNumber),
        Text(session.department),
        Text(session.operatorName ?? '—'),
        Text(Fmt.dateTime(session.openedAt)),
        moneyText(Fmt.usd(session.expectedCash)),
        moneyText(Fmt.usd(session.actualCash ?? 0)),
        moneyText(Fmt.usd(session.variance ?? 0)),
      ]).toList(),
    );
    // Legacy presentation below is unreachable and retained temporarily only to
    // keep this large screen stable while its mobile history layout is replaced.
    final shifts = const [
      ('SH-0104', 'TILL-01', 'Grocery', 'Blessed Zhou', '23 Nov · 08:01', '18:04', r'$100.00', r'$1,740.20', r'$1,840.20', r'$1,840.20', r'$0.00', 'Reconciled', true),
      ('SH-0103', 'TILL-02', 'Butchery', 'Tariro Ncube', '23 Nov · 08:09', '18:12', r'$100.00', r'$1,104.50', r'$1,204.50', r'$1,199.50', r'-$5.00', 'Shortage', false),
    ];

    if (!mobile) {
      return DataPanel(
        columns: const ['Shift #', 'Till', 'Dept', 'Cashier', 'Opened', 'Closed', 'Float', 'Sales', 'Expected', 'Actual', 'Variance', 'Status'],
        rows: shifts.map((s) => [
          Text(s.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(s.$2),
          Text(s.$3),
          Text(s.$4),
          Text(s.$5),
          Text(s.$6),
          moneyText(s.$7),
          moneyText(s.$8),
          moneyText(s.$9),
          moneyText(s.$10),
          moneyText(s.$11, color: s.$13 ? AppColors.success : AppColors.error),
          StatusBadge(s.$12, color: s.$13 ? AppColors.success : AppColors.error),
        ]).toList(),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: shifts.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final s = shifts[i];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('${s.$1} · ${s.$2}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    StatusBadge(s.$12, color: s.$13 ? AppColors.success : AppColors.error),
                  ],
                ),
                const SizedBox(height: 4),
                Text('${s.$4} · ${s.$3} · ${s.$5} → ${s.$6}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                const Divider(height: 16),
                Row(
                  children: [
                    Expanded(child: _MiniStat('Expected', s.$9)),
                    Expanded(child: _MiniStat('Counted', s.$10)),
                    Expanded(child: _MiniStat('Variance', s.$11, color: s.$13 ? AppColors.success : AppColors.error)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.bold = false});
  final String label, value;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: bold ? const TextStyle(fontWeight: FontWeight.w700) : AppText.bodyMuted),
            Text(value, style: bold ? AppText.money : const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
          ],
        ),
      );
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.label, this.value, {this.color});
  final String label, value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.microLabel),
          const SizedBox(height: 2),
          Text(value, style: AppText.money.copyWith(color: color ?? AppColors.ink)),
        ],
      );
}
