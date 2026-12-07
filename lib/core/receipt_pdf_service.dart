import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'dummy_data.dart';
import 'formatters.dart';

class ReceiptPdfService {
  const ReceiptPdfService._();

  static Future<Uint8List> build(Sale sale) async {
    final document = pw.Document();
    final logoData = await rootBundle.load('assets/images/primechoice.jpg');
    final logo = pw.MemoryImage(logoData.buffer.asUint8List());
    final pageHeight = (165 + sale.items.length * 12) * PdfPageFormat.mm;
    final muted = PdfColor.fromHex('#667085');
    final green = PdfColor.fromHex('#087443');

    pw.Widget meta(String label, String value) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(label, style: pw.TextStyle(fontSize: 7, color: muted)),
              pw.SizedBox(width: 8),
              pw.Expanded(
                child: pw.Text(
                  value,
                  textAlign: pw.TextAlign.right,
                  style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold),
                ),
              ),
            ],
          ),
        );

    pw.Widget divider() => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 5),
          child: pw.Divider(color: PdfColor.fromHex('#cbd5e1'), thickness: .5),
        );

    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(80 * PdfPageFormat.mm, pageHeight),
        margin: const pw.EdgeInsets.fromLTRB(5, 5, 5, 5),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Center(child: pw.Image(logo, width: 24 * PdfPageFormat.mm, height: 17 * PdfPageFormat.mm, fit: pw.BoxFit.contain)),
            pw.SizedBox(height: 3),
            pw.Text('PRIME CHOICE', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, letterSpacing: 1.2)),
            pw.Text('GROCERY  |  BUTCHERY  |  RETAIL', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 6, color: muted, letterSpacing: .8)),
            pw.SizedBox(height: 3),
            pw.Text('2359 Kuwadzana 4 55th Street', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7, color: muted)),
            pw.Text('Tel: +263 77 460 5197', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7, color: muted)),
            pw.SizedBox(height: 4),
            pw.Center(
              child: pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: pw.BoxDecoration(color: PdfColor.fromHex('#e8f5ee'), borderRadius: pw.BorderRadius.circular(3)),
                child: pw.Text('MAIN BRANCH', style: pw.TextStyle(fontSize: 7, color: green, fontWeight: pw.FontWeight.bold)),
              ),
            ),
            divider(),
            if (sale.status == 'voided')
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 5),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#fee2e2'),
                  border: pw.Border.all(color: PdfColor.fromHex('#dc2626')),
                  borderRadius: pw.BorderRadius.circular(3),
                ),
                child: pw.Text(
                  'VOIDED RECEIPT',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    color: PdfColor.fromHex('#dc2626'),
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            if (sale.status == 'voided') pw.SizedBox(height: 5),
            meta('Receipt #', sale.receiptNumber),
            meta('Date & Time', Fmt.dateTime(sale.dateTime)),
            meta('Cashier / Till', '${sale.cashierName} (${sale.tillNumber})'),
            meta('Customer', sale.customerName),
            meta('Sale Type', sale.saleType),
            if (sale.status == 'voided' && sale.voidReason.isNotEmpty)
              meta('Void Reason', sale.voidReason),
            divider(),
            pw.Row(children: [
              pw.Expanded(flex: 5, child: pw.Text('ITEM / DESC', style: _headerStyle)),
              pw.Expanded(flex: 2, child: pw.Text('QTY', textAlign: pw.TextAlign.center, style: _headerStyle)),
              pw.Expanded(flex: 3, child: pw.Text('PRICE', textAlign: pw.TextAlign.right, style: _headerStyle)),
              pw.Expanded(flex: 3, child: pw.Text('TOTAL', textAlign: pw.TextAlign.right, style: _headerStyle)),
            ]),
            pw.SizedBox(height: 4),
            ...sale.items.map((item) => pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(children: [
                    pw.Expanded(flex: 5, child: pw.Text(item.productName, style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold))),
                    pw.Expanded(flex: 2, child: pw.Text('${Fmt.qty(item.quantity, isWeighed: item.unit.toLowerCase() == 'kg')} ${item.unit}', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 6.5, color: muted))),
                    pw.Expanded(flex: 3, child: pw.Text(Fmt.usd(item.unitPrice), textAlign: pw.TextAlign.right, style: pw.TextStyle(fontSize: 6.5, color: muted))),
                    pw.Expanded(flex: 3, child: pw.Text(Fmt.usd(item.lineTotal), textAlign: pw.TextAlign.right, style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold))),
                  ]),
                )),
            divider(),
            meta('Subtotal', Fmt.usd(sale.subtotal)),
            if (sale.discount > 0) meta('Discount', '-${Fmt.usd(sale.discount)}'),
            if (sale.tax > 0) meta('Tax', Fmt.usd(sale.tax)),
            pw.SizedBox(height: 4),
            pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
              pw.Text('TOTAL USD', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
              pw.Text(Fmt.usd(sale.total), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
            ]),
            divider(),
            meta('Payment Method', sale.paymentMethod),
            if (sale.tenderedAmount != null) meta('Amount Tendered', Fmt.usd(sale.tenderedAmount!)),
            if (sale.changeAmount != null) meta('Change Returned', Fmt.usd(sale.changeAmount!)),
            divider(),
            pw.Center(
              child: pw.BarcodeWidget(
                barcode: pw.Barcode.code128(),
                data: sale.receiptNumber,
                width: 53 * PdfPageFormat.mm,
                height: 12 * PdfPageFormat.mm,
                drawText: true,
                textStyle: const pw.TextStyle(fontSize: 6),
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Text('THANK YOU FOR SHOPPING AT PRIME CHOICE!', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)),
            pw.Text('Receipt valid for 48 hours for exchange with original slip.', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 6, color: muted)),
          ],
        ),
      ),
    );
    return document.save();
  }

  static final _headerStyle = pw.TextStyle(
    fontSize: 6,
    fontWeight: pw.FontWeight.bold,
    color: PdfColor.fromHex('#667085'),
  );
}
