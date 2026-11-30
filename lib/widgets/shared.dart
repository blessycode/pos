import 'package:flutter/material.dart';
import '../core/theme.dart';

// ─── Brand Logo (White Mount) ──────────────────────────────
class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.height = 44,
    this.showText = false,
    this.darkText = false,
  });

  final double height;
  final bool showText;
  final bool darkText;

  @override
  Widget build(BuildContext context) {
    final logoMount = Container(
      padding: EdgeInsets.symmetric(
        horizontal: height * 0.22,
        vertical: height * 0.12,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Image.asset(
        'assets/images/primechoice.jpg',
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.storefront_rounded, color: AppColors.primary, size: height * 0.7),
            const SizedBox(width: 6),
            Text(
              'Prime Choice',
              style: TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.w700,
                fontSize: height * 0.36,
              ),
            ),
          ],
        ),
      ),
    );

    if (!showText) return logoMount;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        logoMount,
        const SizedBox(width: AppSpacing.md),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Prime Choice',
                style: TextStyle(
                  color: darkText ? Colors.white : AppColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 1),
              Text(
                'GROCERY & BUTCHERY',
                style: TextStyle(
                  color: darkText ? AppColors.sidebarMuted : AppColors.muted,
                  fontSize: 9,
                  letterSpacing: 1.0,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// Keep AppLogo alias for backwards compatibility
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.dark = false, this.size = 1.0});
  final bool dark;
  final double size;

  @override
  Widget build(BuildContext context) => BrandLogo(
        height: 34 * size,
        showText: true,
        darkText: dark,
      );
}

// ─── Status Badge (Icon + Text, Accessible) ────────────────
class StatusBadge extends StatelessWidget {
  const StatusBadge(
    this.text, {
    super.key,
    this.color = AppColors.primary,
    this.icon,
  });
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
            ] else ...[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
            ],
            Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
}

// Alias for compatibility
class StatusPill extends StatelessWidget {
  const StatusPill(this.text, {super.key, this.color = AppColors.primary, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => StatusBadge(text, color: color, icon: icon);
}

// ─── Compact KPI Card (Content-Driven Height) ─────────────
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    this.trend,
    this.subtitle,
    required this.icon,
    required this.color,
    this.onTap,
  });

  final String label;
  final String value;
  final String? trend;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final compact = AppBreakpoints.isMobile(context);
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: EdgeInsets.all(compact ? 14 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, color: color, size: 18),
                  ),
                  const Spacer(),
                  if (trend != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        trend!,
                        style: TextStyle(
                          color: color,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                value,
                style: AppText.cardValue.copyWith(fontSize: compact ? 20 : 22),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: AppText.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: const TextStyle(fontSize: 11, color: AppColors.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// Backwards-compatible alias
class MetricCard extends KpiCard {
  const MetricCard({
    super.key,
    required super.label,
    required super.value,
    super.trend,
    required super.icon,
    required super.color,
  });
}

// ─── Responsive Metric Grid (Intrinsic Height, Zero Overflow) ─
class ResponsiveKpiGrid extends StatelessWidget {
  const ResponsiveKpiGrid({
    super.key,
    required this.cards,
    this.mobileColumns = 2,
    this.tabletColumns = 2,
    this.desktopColumns = 4,
    this.spacing = AppSpacing.md,
  });

  final List<Widget> cards;
  final int mobileColumns;
  final int tabletColumns;
  final int desktopColumns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= AppBreakpoints.tablet
            ? desktopColumns
            : w >= AppBreakpoints.mobile
                ? tabletColumns
                : (w < 300 ? 1 : mobileColumns);

        final rows = <Widget>[];
        for (var i = 0; i < cards.length; i += cols) {
          final slice = cards.skip(i).take(cols).toList();
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = 0; j < cols; j++) ...[
                    if (j > 0) SizedBox(width: spacing),
                    Expanded(
                      child: j < slice.length ? slice[j] : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
          if (i + cols < cards.length) rows.add(SizedBox(height: spacing));
        }
        return Column(children: rows);
      },
    );
  }
}

// ─── Summary Row (Compact Strip) ───────────────────────────
class SummaryRow extends StatelessWidget {
  const SummaryRow({super.key, required this.items});
  final List<(String, String, Color)> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final mobile = box.maxWidth < AppBreakpoints.mobile;
        final cols = mobile ? 2 : items.length.clamp(1, 4);
        return Card(
          child: Padding(
            padding: EdgeInsets.all(mobile ? 12 : 16),
            child: Column(
              children: [
                for (var i = 0; i < items.length; i += cols) ...[
                  if (i > 0) const Divider(height: 20),
                  Row(
                    children: [
                      for (var j = 0; j < cols; j++) ...[
                        if (j > 0) const SizedBox(width: 12),
                        Expanded(
                          child: (i + j) < items.length
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      items[i + j].$1,
                                      style: AppText.microLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      items[i + j].$2,
                                      style: TextStyle(
                                        color: items[i + j].$3,
                                        fontSize: mobile ? 15 : 17,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

// ─── Segmented Tab Bar (High Contrast Active & Inactive) ────
class SegmentedTabBar extends StatelessWidget {
  const SegmentedTabBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> tabs;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.backgroundAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: List.generate(tabs.length, (i) {
          final active = i == selectedIndex;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                decoration: BoxDecoration(
                  color: active ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          )
                        ]
                      : null,
                ),
                child: Text(
                  tabs[i],
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? AppColors.primary : AppColors.ink,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ─── Search Field ──────────────────────────────────────────
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
    this.suffix,
  });
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 13, color: AppColors.ink),
      decoration: InputDecoration(
        isDense: true,
        prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppColors.muted),
        suffixIcon: suffix,
        hintText: hint,
      ),
    );
  }
}

// ─── Screen Frame (Page Header + Content) ──────────────────
class ScreenFrame extends StatelessWidget {
  const ScreenFrame({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.child,
    this.actionLabel,
    this.actionIcon = Icons.add_rounded,
    this.onAction,
    this.tabs,
    this.secondaryActionLabel,
    this.secondaryActionIcon,
    this.onSecondaryAction,
  });

  final String eyebrow, title, description;
  final Widget child;
  final String? actionLabel;
  final IconData actionIcon;
  final VoidCallback? onAction;
  final List<Widget>? tabs;
  final String? secondaryActionLabel;
  final IconData? secondaryActionIcon;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final mobile = box.maxWidth < AppBreakpoints.mobile;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            mobile ? AppSpacing.lg : AppSpacing.xxl,
            mobile ? AppSpacing.lg : AppSpacing.xl,
            mobile ? AppSpacing.lg : AppSpacing.xxl,
            AppSpacing.xxxl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (mobile) ...[
                    Text(
                      eyebrow.toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: AppText.pageTitle.copyWith(fontSize: 22),
                          ),
                        ),
                        if (secondaryActionLabel != null) ...[
                          IconButton(
                            onPressed: onSecondaryAction,
                            icon: Icon(secondaryActionIcon ?? Icons.download_outlined, size: 20),
                            tooltip: secondaryActionLabel,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(description, style: AppText.bodyMuted),
                    if (actionLabel != null) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: onAction,
                          icon: Icon(actionIcon, size: 18),
                          label: Text(actionLabel!),
                        ),
                      ),
                    ],
                  ] else ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                eyebrow.toUpperCase(),
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(title, style: AppText.pageTitle),
                              const SizedBox(height: 4),
                              Text(description, style: AppText.bodyMuted),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        if (secondaryActionLabel != null) ...[
                          OutlinedButton.icon(
                            onPressed: onSecondaryAction,
                            icon: Icon(secondaryActionIcon ?? Icons.download_outlined, size: 18),
                            label: Text(secondaryActionLabel!),
                          ),
                          const SizedBox(width: 10),
                        ],
                        if (actionLabel != null)
                          ElevatedButton.icon(
                            onPressed: onAction,
                            icon: Icon(actionIcon, size: 18),
                            label: Text(actionLabel!),
                          ),
                      ],
                    ),
                  ],
                  if (tabs != null) ...[
                    const SizedBox(height: AppSpacing.lg),
                    Wrap(spacing: 8, runSpacing: 8, children: tabs!),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  child,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─── Data Panel (Desktop / Tablet Table) ───────────────────
class DataPanel extends StatelessWidget {
  const DataPanel({super.key, required this.columns, required this.rows});
  final List<String> columns;
  final List<List<Widget>> rows;

  @override
  Widget build(BuildContext context) => Card(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(const Color(0xFFF3F6F4)),
              headingTextStyle: const TextStyle(
                color: AppColors.muted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
              dataTextStyle: const TextStyle(
                color: AppColors.ink,
                fontSize: 13,
              ),
              columnSpacing: 28,
              horizontalMargin: 16,
              dataRowMinHeight: 50,
              dataRowMaxHeight: 60,
              columns: columns
                  .map((c) => DataColumn(label: Text(c.toUpperCase())))
                  .toList(),
              rows: rows
                  .map((r) => DataRow(cells: r.map((w) => DataCell(w)).toList()))
                  .toList(),
            ),
          ),
        ),
      );
}

// ─── Money Text ────────────────────────────────────────────
Widget moneyText(String value, {Color? color}) => Text(
      value,
      style: AppText.money.copyWith(color: color ?? AppColors.ink),
    );

// ─── Action Icons ──────────────────────────────────────────
Widget actionIcons({
  VoidCallback? onView,
  VoidCallback? onEdit,
  VoidCallback? onDelete,
}) =>
    Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onView != null)
          IconButton(
            onPressed: onView,
            icon: const Icon(Icons.visibility_outlined, size: 18, color: AppColors.muted),
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            tooltip: 'View details',
          ),
        if (onEdit != null)
          IconButton(
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.primary),
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            tooltip: 'Edit',
          ),
        if (onDelete != null)
          IconButton(
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.error),
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            tooltip: 'Remove',
          ),
      ],
    );

// ─── Empty State ───────────────────────────────────────────
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.backgroundAlt,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 32, color: AppColors.muted),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                  fontSize: 15,
                ),
                textAlign: TextAlign.center,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: AppText.bodyMuted,
                  textAlign: TextAlign.center,
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 16),
                OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      );
}

// ─── Responsive Sheet or Dialog ────────────────────────────
Future<T?> showAppSheetOrDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  if (AppBreakpoints.isMobile(context)) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: builder(ctx),
      ),
    );
  }
  return showDialog<T>(
    context: context,
    builder: builder,
  );
}

// ─── Form Dialog / Bottom Sheet Helper ─────────────────────
Future<Map<String, String>?> showFormDialog(
  BuildContext context,
  String title,
  List<String> fields, {
  Map<String, String>? initial,
  List<String>? dropdownFields,
  Map<String, List<String>>? dropdownOptions,
  String saveLabel = 'Save',
  String? description,
}) async {
  final controllers = {
    for (final f in fields)
      f: TextEditingController(
        text: initial != null ? (initial[f] ?? '') : '',
      )
  };
  final dropdowns = <String, String?>{};
  if (dropdownFields != null) {
    for (final f in dropdownFields) {
      final options = dropdownOptions?[f] ?? const <String>[];
      dropdowns[f] = (initial != null ? initial[f] : null) ??
          (options.isEmpty ? null : options.first);
    }
  }

  Widget buildContent(BuildContext ctx, StateSetter setState) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (description != null) ...[
          Text(description, style: AppText.bodyMuted),
          const SizedBox(height: 14),
        ],
        ...fields.map((f) {
          if (dropdownFields?.contains(f) ?? false) {
            final options = dropdownOptions?[f] ?? [];
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(f, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.ink)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: dropdowns[f],
                    items: options
                        .map((o) => DropdownMenuItem(
                              value: o,
                              child: Text(o, style: const TextStyle(fontSize: 13)),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => dropdowns[f] = v),
                    decoration: const InputDecoration(isDense: true),
                  ),
                ],
              ),
            );
          }
          final lower = f.toLowerCase();
          final isNum = lower.contains('price') ||
              lower.contains('amount') ||
              lower.contains('stock') ||
              lower.contains('limit') ||
              lower.contains('balance') ||
              lower.contains('quantity') ||
              lower.contains('float') ||
              lower.contains('level') ||
              lower.contains('pin');
          final isSecret = lower.contains('password') || lower.contains('pin');
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(f, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.ink)),
                const SizedBox(height: 6),
                TextField(
                  controller: controllers[f],
                  obscureText: isSecret,
                  enableSuggestions: !isSecret,
                  autocorrect: !isSecret,
                  keyboardType: isNum
                      ? const TextInputType.numberWithOptions(decimal: true)
                      : null,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Enter $f',
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  void submit(BuildContext ctx) {
    final result = {
      for (final e in controllers.entries) e.key: e.value.text,
      for (final e in dropdowns.entries) e.key: e.value ?? '',
    };
    Navigator.pop(ctx, result);
  }

  return showAppSheetOrDialog<Map<String, String>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        if (AppBreakpoints.isMobile(ctx)) {
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.88),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 8),
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                    child: Row(
                      children: [
                        Expanded(child: Text(title, style: AppText.sectionTitle)),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                      child: buildContent(ctx, setState),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(top: BorderSide(color: AppColors.borderLight)),
                    ),
                    child: Row(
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
                            onPressed: () => submit(ctx),
                            child: Text(saveLabel),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return AlertDialog(
          title: Text(title, style: AppText.sectionTitle),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(child: buildContent(ctx, setState)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => submit(ctx),
              child: Text(saveLabel),
            ),
          ],
        );
      },
    ),
  );
}
