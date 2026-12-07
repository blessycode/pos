import 'package:flutter/material.dart';
import 'package:file_saver/file_saver.dart';
import 'package:printing/printing.dart';

import '../core/theme.dart';
import '../core/dummy_data.dart';
import '../core/formatters.dart';
import '../core/receipt_pdf_service.dart';

class ReceiptScreen extends StatelessWidget {
  const ReceiptScreen({super.key, required this.sale, required this.onNewSale});

  final Sale sale;
  final VoidCallback onNewSale;

  @override
  Widget build(BuildContext context) {
    final isGrocery = sale.department == 'GROCERY';
    const branchLabel = 'MAIN BRANCH';
    final accent = isGrocery ? AppColors.grocery : AppColors.butchery;

    return Scaffold(
      backgroundColor: const Color(0xFFE8ECE9),
      appBar: AppBar(
        title: const Text(
          'Sale Receipt',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: false,
        actions: [
          TextButton.icon(
            onPressed: () => _downloadPdf(context),
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('PDF'),
          ),
          TextButton.icon(
            onPressed: () => _printReceipt(context),
            icon: const Icon(Icons.print_rounded, size: 18),
            label: const Text('Print'),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              onPressed: onNewSale,
              icon: const Icon(Icons.add, size: 16),
              label: const Text(
                'New Sale',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 80mm Thermal Receipt Simulation
              Container(
                width: 380,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Perforated top decoration
                    _PerforatedEdge(isTop: true),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Header
                          Center(
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Image.asset(
                                    'assets/images/primechoice.jpg',
                                    height: 54,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, _, _) => Icon(
                                      Icons.storefront_rounded,
                                      color: accent,
                                      size: 32,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'PRIME CHOICE',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                                const Text(
                                  'GROCERY • BUTCHERY • RETAIL',
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.muted,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  '2359 Kuwadzana 4 55th Street\nTel: +263 77 460 5197',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: AppColors.muted,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    branchLabel,
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w900,
                                      color: accent,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),
                          const _DashedLine(),
                          const SizedBox(height: 10),

                          // Metadata
                          if (sale.status == 'voided') ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: AppColors.error.withValues(alpha: 0.1),
                                border: Border.all(color: AppColors.error),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'VOIDED RECEIPT',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          _ReceiptMetaRow('Receipt #', sale.receiptNumber),
                          _ReceiptMetaRow(
                            'Date & Time',
                            Fmt.dateTime(sale.dateTime),
                          ),
                          _ReceiptMetaRow(
                            'Cashier / Till',
                            '${sale.cashierName} (${sale.tillNumber})',
                          ),
                          _ReceiptMetaRow('Customer', sale.customerName),
                          _ReceiptMetaRow('Sale Type', sale.saleType),
                          if (sale.status == 'voided' && sale.voidReason.isNotEmpty)
                            _ReceiptMetaRow('Void Reason', sale.voidReason),

                          const SizedBox(height: 10),
                          const _DashedLine(),
                          const SizedBox(height: 10),

                          // Column Headers
                          const Row(
                            children: [
                              Expanded(
                                flex: 5,
                                child: Text('ITEM / DESC', style: _headerStyle),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  'QTY',
                                  textAlign: TextAlign.center,
                                  style: _headerStyle,
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  'PRICE',
                                  textAlign: TextAlign.right,
                                  style: _headerStyle,
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  'TOTAL',
                                  textAlign: TextAlign.right,
                                  style: _headerStyle,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),

                          // Item Lines
                          ...sale.items.map(
                            (item) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: Text(
                                      item.productName,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      '${Fmt.qty(item.quantity, isWeighed: item.unit.toLowerCase() == "kg")} ${item.unit}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      Fmt.usd(item.unitPrice),
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      Fmt.usd(item.lineTotal),
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 10),
                          const _DashedLine(),
                          const SizedBox(height: 10),

                          // Totals
                          _ReceiptTotalRow('Subtotal', Fmt.usd(sale.subtotal)),
                          if (sale.discount > 0)
                            _ReceiptTotalRow(
                              'Discount',
                              '-${Fmt.usd(sale.discount)}',
                              color: AppColors.error,
                            ),
                          if (sale.tax > 0)
                            _ReceiptTotalRow(
                              'Tax (VAT 15%)',
                              Fmt.usd(sale.tax),
                            ),

                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'TOTAL USD',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                Fmt.usd(sale.total),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),

                          if (sale.zwgTotal != null ||
                              sale.exchangeRate != null) ...[
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'EQUIV. ZWG (@ 1 USD = ${sale.exchangeRate?.toStringAsFixed(2) ?? "36.50"})',
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    color: AppColors.muted,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  Fmt.zwg(
                                    sale.zwgTotal ??
                                        (sale.total *
                                            (sale.exchangeRate ?? 36.50)),
                                  ),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ],

                          const SizedBox(height: 10),
                          const _DashedLine(),
                          const SizedBox(height: 10),

                          // Payment Breakdown
                          _ReceiptTotalRow(
                            'Payment Method',
                            sale.paymentMethod,
                          ),
                          if (sale.tenderedAmount != null &&
                              sale.tenderedAmount! > 0)
                            _ReceiptTotalRow(
                              'Amount Tendered',
                              sale.paymentMethod == 'Cash ZWG'
                                  ? 'ZWG ${sale.tenderedAmount!.toStringAsFixed(2)}'
                                  : Fmt.usd(sale.tenderedAmount!),
                            ),
                          if (sale.changeAmount != null &&
                              sale.changeAmount! >= 0)
                            _ReceiptTotalRow(
                              'Change Returned',
                              sale.paymentMethod == 'Cash ZWG'
                                  ? 'ZWG ${sale.changeAmount!.toStringAsFixed(2)}'
                                  : Fmt.usd(sale.changeAmount!),
                              bold: true,
                            ),

                          const SizedBox(height: 14),
                          const _DashedLine(),
                          const SizedBox(height: 16),

                          // Barcode graphic representation
                          Center(
                            child: Column(
                              children: [
                                Container(
                                  height: 38,
                                  width: 220,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.04),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: List.generate(
                                      42,
                                      (i) => Container(
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 1.2,
                                        ),
                                        width: (i % 3 == 0)
                                            ? 2.5
                                            : (i % 2 == 0 ? 1.5 : 1.0),
                                        height: 28,
                                        color: Colors.black87,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  sale.receiptNumber,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    letterSpacing: 2,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),
                          // Footer notes
                          const Center(
                            child: Text(
                              'THANK YOU FOR SHOPPING AT PRIME CHOICE!\n'
                              'Goods once opened cannot be returned.\n'
                              'Receipt valid for 48 hours for exchange with original slip.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 8.5,
                                color: AppColors.muted,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Perforated bottom edge
                    _PerforatedEdge(isTop: false),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Bottom quick actions
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                    ),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, size: 16),
                    label: const Text('Back to Register'),
                  ),
                  const SizedBox(width: 14),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 14,
                      ),
                    ),
                    onPressed: onNewSale,
                    icon: const Icon(Icons.point_of_sale, size: 18),
                    label: const Text('Start Next Sale'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _downloadPdf(BuildContext context) async {
    try {
      final bytes = await ReceiptPdfService.build(sale);
      await FileSaver.instance.saveFile(
        name: 'receipt_${sale.receiptNumber}',
        bytes: bytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Receipt PDF saved.'),
            backgroundColor: AppColors.primary,
          ),
        );
    } catch (error) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Could not save receipt: $error'),
            backgroundColor: AppColors.error,
          ),
        );
    }
  }

  Future<void> _printReceipt(BuildContext context) async {
    try {
      final info = await Printing.info();
      if (!info.canPrint) {
        throw StateError('No Android print service is available. Enable your Bluetooth printer app\'s Print Service in Android Settings.');
      }
      final bytes = await ReceiptPdfService.build(sale);
      await Printing.layoutPdf(
        name: 'PrimeChoice ${sale.receiptNumber}',
        onLayout: (_) async => bytes,
      );
    } catch (error) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Printing failed: $error'),
            backgroundColor: AppColors.error,
          ),
        );
    }
  }

  void _showPrintDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.print_rounded, color: AppColors.primary),
            SizedBox(width: 10),
            Text(
              'Thermal Printer',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sending receipt to 80mm thermal receipt printer (EPSON TM-T88VI @ 192.168.1.120)...',
              style: TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${sale.receiptNumber} · 1 Copy queued',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

const _headerStyle = TextStyle(
  fontSize: 9,
  fontWeight: FontWeight.w900,
  color: AppColors.muted,
  letterSpacing: 0.5,
);

class _ReceiptMetaRow extends StatelessWidget {
  const _ReceiptMetaRow(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.muted),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class _ReceiptTotalRow extends StatelessWidget {
  const _ReceiptTotalRow(
    this.label,
    this.value, {
    this.color,
    this.bold = false,
  });
  final String label, value;
  final Color? color;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2.5),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: bold ? 12 : 11,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            color: color ?? AppColors.ink,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: bold ? 13 : 11,
            fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
            color: color ?? AppColors.ink,
          ),
        ),
      ],
    ),
  );
}

class _DashedLine extends StatelessWidget {
  const _DashedLine();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final boxWidth = constraints.constrainWidth();
      const dashWidth = 4.0;
      const dashSpace = 3.0;
      final dashCount = (boxWidth / (dashWidth + dashSpace)).floor();
      return Flex(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        direction: Axis.horizontal,
        children: List.generate(dashCount, (_) {
          return const SizedBox(
            width: dashWidth,
            height: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(color: Color(0xFFCCD6D0)),
            ),
          );
        }),
      );
    },
  );
}

class _PerforatedEdge extends StatelessWidget {
  const _PerforatedEdge({required this.isTop});
  final bool isTop;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 10,
    child: Row(
      children: List.generate(
        38,
        (i) => Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFE8ECE9),
              borderRadius: BorderRadius.vertical(
                bottom: isTop ? const Radius.circular(5) : Radius.zero,
                top: !isTop ? const Radius.circular(5) : Radius.zero,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
