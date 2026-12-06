import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/api_service.dart';
import '../widgets/shared.dart';

class AuditScreen extends StatefulWidget {
  const AuditScreen({super.key});
  @override
  State<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends State<AuditScreen> {
  String _query = '';
  String _moduleFilter = 'All';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ApiService.instance.refreshAuditLogs().timeout(const Duration(seconds: 20));
    } on ApiException catch (error) {
      _error = error.message;
    } catch (error) {
      _error = 'Could not load the audit trail. Check the connection and tap Refresh.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<AuditLog> get _filtered {
    return DummyData.auditLogs.where((a) {
      if (_moduleFilter != 'All' && a.module != _moduleFilter) return false;
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        return a.userName.toLowerCase().contains(q) ||
            a.action.toLowerCase().contains(q) ||
            a.reference.toLowerCase().contains(q) ||
            a.details.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }

  IconData _moduleIcon(String mod) => switch (mod) {
        'Sales' => Icons.receipt_long_outlined,
        'Inventory' => Icons.inventory_2_outlined,
        'Settings' => Icons.tune_rounded,
        'Cash Session' => Icons.point_of_sale_outlined,
        _ => Icons.history_outlined,
      };

  Color _actionColor(String action) {
    final value = action.toLowerCase();
    if (value.contains('created') || value.contains('opened') || value.contains('process sale')) return AppColors.success;
    if (value.contains('updated') || value.contains('adjust') || value.contains('stock change')) return AppColors.warning;
    if (value.contains('closed')) return AppColors.info;
    if (value.contains('deleted') || value.contains('refund') || value.contains('deactiv')) return AppColors.error;
    return AppColors.muted;
  }

  void _openDetails(AuditLog a) {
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
                Icon(_moduleIcon(a.module), color: _actionColor(a.action)),
                const SizedBox(width: 10),
                Expanded(child: Text('${a.module} · ${a.action}', style: AppText.sectionTitle)),
                StatusBadge(a.department, color: a.department == 'Grocery' ? AppColors.grocery : (a.department == 'Butchery' ? AppColors.butchery : AppColors.muted)),
              ],
            ),
            const Divider(height: 22),
            _InfoRow('Timestamp', a.timestamp),
            _InfoRow('Actor', a.userName),
            _InfoRow('Reference', a.reference),
            const SizedBox(height: 10),
            const Text('Event Details', style: AppText.microLabel),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(a.details, style: AppText.body),
            ),
            const SizedBox(height: 14),
            const Row(
              children: [
                Icon(Icons.lock_outline, size: 14, color: AppColors.muted),
                SizedBox(width: 6),
                Text('Read-only immutable audit entry', style: TextStyle(fontSize: 11, color: AppColors.muted)),
              ],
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

    return ScreenFrame(
      eyebrow: 'Governance & Integrity',
      title: 'Audit Trail',
      description: 'Read-only chronological activity ledger across sales, inventory, cash sessions and settings.',
      child: Column(
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSearchField(
                    hint: 'Search user, action, reference, or details',
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['All', 'Sales', 'Inventory', 'Cash Session', 'Operations', 'Settings'].map((m) {
                        final active = _moduleFilter == m;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(m == 'All' ? 'All Modules' : m, style: TextStyle(fontSize: 11, color: active ? Colors.white : AppColors.ink)),
                            selected: active,
                            backgroundColor: Colors.white,
                            selectedColor: AppColors.primary,
                            side: BorderSide(color: active ? AppColors.primary : AppColors.border),
                            onSelected: (_) => setState(() => _moduleFilter = m),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (_error != null)
                        Expanded(child: Text(_error!, style: const TextStyle(fontSize: 11, color: AppColors.error)))
                      else
                        const Spacer(),
                      TextButton.icon(
                        onPressed: _loading ? null : _refresh,
                        icon: _loading
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.refresh, size: 16),
                        label: Text(_loading ? 'Loading' : 'Refresh'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          if (list.isEmpty)
            const Card(child: EmptyState(icon: Icons.fact_check_outlined, title: 'No audit events match filters'))
          else if (mobile)
            // Chronological Activity Timeline on Mobile
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final a = list[i];
                final color = _actionColor(a.action);
                final isLast = i == list.length - 1;
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 34,
                        child: Column(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(_moduleIcon(a.module), size: 14, color: color),
                            ),
                            if (!isLast)
                              Expanded(
                                child: Container(width: 1.5, color: AppColors.border),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: InkWell(
                              onTap: () => _openDetails(a),
                              borderRadius: BorderRadius.circular(14),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${a.userName} · ${a.action}',
                                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                          ),
                                        ),
                                        Text(a.timestamp, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(a.details, style: AppText.bodyMuted),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        StatusBadge(a.module, color: color),
                                        const SizedBox(width: 6),
                                        Text(a.reference, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.ink)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            )
          else
            DataPanel(
              columns: const ['Timestamp', 'User', 'Module', 'Action', 'Department', 'Reference', 'Details'],
              rows: list.map((a) {
                final deptColor = a.department == 'Grocery'
                    ? AppColors.grocery
                    : (a.department == 'Butchery' ? AppColors.butchery : AppColors.muted);
                return [
                  Text(a.timestamp, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(a.userName),
                  Text(a.module),
                  StatusBadge(a.action, color: _actionColor(a.action)),
                  StatusBadge(a.department, color: deptColor),
                  Text(a.reference, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(a.details),
                ];
              }).toList(),
            ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppText.bodyMuted),
            Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
