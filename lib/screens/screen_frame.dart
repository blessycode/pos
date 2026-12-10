import 'package:flutter/material.dart';

const primeGreen = Color(0xFF087443);
const primeInk = Color(0xFF14251C);
const primeMuted = Color(0xFF69786F);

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
  });
  final String eyebrow, title, description;
  final Widget child;
  final String? actionLabel;
  final IconData actionIcon;
  final VoidCallback? onAction;
  final List<Widget>? tabs;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      padding: EdgeInsets.all(box.maxWidth < 600 ? 16 : 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1500),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                runSpacing: 16,
                children: [
                  SizedBox(
                    width: box.maxWidth < 700 ? box.maxWidth : 650,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          eyebrow.toUpperCase(),
                          style: const TextStyle(
                            color: primeGreen,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: box.maxWidth < 500 ? 24 : 30,
                            fontWeight: FontWeight.w900,
                            color: primeInk,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          description,
                          style: const TextStyle(
                            color: primeMuted,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (actionLabel != null)
                    ElevatedButton.icon(
                      onPressed: onAction,
                      icon: Icon(actionIcon, size: 18),
                      label: Text(
                        actionLabel!,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                ],
              ),
              if (tabs != null) ...[
                const SizedBox(height: 20),
                Wrap(spacing: 8, runSpacing: 8, children: tabs!),
              ],
              const SizedBox(height: 22),
              child,
            ],
          ),
        ),
      ),
    ),
  );
}

class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.hint,
    this.filters = const [],
    this.onChanged,
  });
  final String hint;
  final List<String> filters;
  final ValueChanged<String>? onChanged;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          SizedBox(
            width: MediaQuery.sizeOf(context).width < 600
                ? double.infinity
                : 310,
            child: TextField(
              onChanged: onChanged,
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                hintText: hint,
              ),
            ),
          ),
          ...filters.map(
            (f) => OutlinedButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.keyboard_arrow_down, size: 17),
              label: Text(f),
            ),
          ),
          OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.download_outlined, size: 17),
            label: const Text('Export'),
          ),
        ],
      ),
    ),
  );
}

class DataPanel extends StatelessWidget {
  const DataPanel({super.key, required this.columns, required this.rows});
  final List<String> columns;
  final List<List<Widget>> rows;
  @override
  Widget build(BuildContext context) => Card(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(const Color(0xFFF2F6F3)),
          headingTextStyle: const TextStyle(
            color: primeMuted,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: .5,
          ),
          dataTextStyle: const TextStyle(color: primeInk, fontSize: 11),
          columnSpacing: 34,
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

class StatusPill extends StatelessWidget {
  const StatusPill(this.text, {super.key, this.color = primeGreen});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w900),
    ),
  );
}

Future<void> showFormDialog(
  BuildContext context,
  String title,
  List<String> fields,
) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    scrollable: true,
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: fields
              .map(
                (f) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(decoration: InputDecoration(labelText: f)),
                ),
              )
              .toList(),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      ElevatedButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Save'),
      ),
    ],
  ),
);

Widget money(String value) =>
    Text(value, style: const TextStyle(fontWeight: FontWeight.w900));
Widget actions() => const Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Icon(Icons.visibility_outlined, size: 18, color: primeMuted),
    SizedBox(width: 13),
    Icon(Icons.edit_outlined, size: 18, color: primeGreen),
  ],
);
