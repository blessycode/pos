import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';

import 'api_service.dart';

class FileExportService {
  FileExportService._();

  static Future<String> _save({
    required String name,
    required Uint8List bytes,
    required String extension,
    required MimeType mimeType,
  }) async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final path = await FileSaver.instance.saveAs(
        name: name,
        bytes: bytes,
        fileExtension: extension,
        mimeType: mimeType,
      );
      if (path == null) throw StateError('File save was cancelled.');
      return path;
    }
    return FileSaver.instance.saveFile(
      name: name,
      bytes: bytes,
      fileExtension: extension,
      mimeType: mimeType,
    );
  }

  static Future<void> saveSalesExcel() async {
    final bytes = await ApiService.instance.downloadSalesExcel();
    await _save(
      name: 'prime_choice_sales_export',
      bytes: bytes,
      extension: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }

  static Future<void> saveInventoryExcel() async {
    final bytes = await ApiService.instance.downloadInventoryExcel();
    await _save(
      name: 'prime_choice_inventory_report',
      bytes: bytes,
      extension: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }

  static Future<void> saveGrossProfitExcel({
    required String start,
    required String end,
    required String department,
  }) async {
    final bytes = await ApiService.instance.downloadGrossProfitExcel(
      start: start,
      end: end,
      department: department,
    );
    await _save(
      name: 'prime_choice_gross_profit',
      bytes: bytes,
      extension: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }

  static Future<void> saveManagementReportExcel({
    required String type,
    required String start,
    required String end,
    required String department,
  }) async {
    final bytes = await ApiService.instance.downloadManagementReportExcel(
      type: type,
      start: start,
      end: end,
      department: department,
    );
    await _save(
      name: 'prime_choice_${type}_report',
      bytes: bytes,
      extension: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }

  static Future<void> saveReceiptPdf(String receiptNumber) async {
    final bytes = await ApiService.instance.downloadReceiptPdf(receiptNumber);
    await _save(
      name: 'receipt_$receiptNumber',
      bytes: bytes,
      extension: 'pdf',
      mimeType: MimeType.pdf,
    );
  }
}
