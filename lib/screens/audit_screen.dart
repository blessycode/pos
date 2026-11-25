
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../widgets/shared.dart';

class AuditScreen extends StatefulWidget {
  const AuditScreen({super.key});
  @override
  State<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends State<AuditScreen> {
  String _query = '';

  List<AuditLog> get _filtered {
    if (_query.isEmpty) return DummyData.auditLogs;
    final q = _query.toLowerCase();
    return DummyData.auditLogs.where((a) =>
      a.userName.toLowerCase().contains(q) ||
      a.action.toLowerCase().contains(q) ||
      a.reference.toLowerCase().contains(q) ||
      a.details.toLowerCase().contains(q)
    ).toList();
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;

    return ScreenFrame(
      eyebrow: 'Governance & Security',
      title: 'Audit Trail Logs',
      description: 'Immutable chronological ledger of sales transactions, stock updates, user actions, and system events.',
      child: Column(
        children: [
          SummaryRow(items: [
            ('TOTAL AUDITED EVENTS', '${DummyData.auditLogs.length}', AppColors.ink),
            ('MODULES LOGGED', 'Sales, Inventory, Auth, Settings', AppColors.primary),
          ]),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: 320,
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(Icons.search, size: 20),
                    hintText: 'Search user, action, reference, details',
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          DataPanel(
            columns: const ['Timestamp', 'User', 'Module', 'Action', 'Department', 'Reference', 'Details'],
            rows: list.map((a) {
              final deptColor = a.department == 'Grocery' ? AppColors.grocery : (a.department == 'Butchery' ? AppColors.butchery : Colors.grey);
              return [
                Text(a.timestamp, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(a.userName),
                Text(a.module),
                StatusPill(a.action, color: a.action == 'Created' ? AppColors.primary : (a.action == 'Adjusted' ? AppColors.warning : const Color(0xFF6366F1))),
                StatusPill(a.department, color: deptColor),
                Text(a.reference, style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(a.details),
              ];
            }).toList(),
          ),
        ],
      ),
    );
  }
}
