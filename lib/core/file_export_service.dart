import 'package:file_saver/file_saver.dart';

import 'api_service.dart';

class FileExportService {
  FileExportService._();

  static Future<void> saveSalesExcel() async {
    final bytes = await ApiService.instance.downloadSalesExcel();
    await FileSaver.instance.saveFile(
      name: 'prime_choice_sales_export',
      bytes: bytes,
      fileExtension: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }

  static Future<void> saveInventoryExcel() async {
    final bytes = await ApiService.instance.downloadInventoryExcel();
    await FileSaver.instance.saveFile(
      name: 'prime_choice_inventory_report',
      bytes: bytes,
      fileExtension: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }

  static Future<void> saveReceiptPdf(String receiptNumber) async {
    final bytes = await ApiService.instance.downloadReceiptPdf(receiptNumber);
    await FileSaver.instance.saveFile(
      name: 'receipt_$receiptNumber',
      bytes: bytes,
      fileExtension: 'pdf',
      mimeType: MimeType.pdf,
    );
  }
}
