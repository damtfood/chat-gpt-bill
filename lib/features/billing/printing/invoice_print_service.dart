import 'package:drift/drift.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../../core/database/app_database.dart';

class InvoicePrintService {
  InvoicePrintService(this.db);
  final AppDatabase db;

  Future<void> printInvoice(int invoiceId, {bool thermal80mm = false}) async {
    final invoice = await db.customSelect('''
      SELECT i.*, c.name AS customer_name, c.mobile AS customer_mobile,
        b.business_name, b.address AS business_address, b.mobile AS business_mobile,
        b.gstin AS business_gstin
      FROM invoices i
      LEFT JOIN customers c ON c.id=i.customer_id
      CROSS JOIN business_settings b
      WHERE i.id=? AND b.id=1
    ''', variables: [Variable.withInt(invoiceId)]).getSingle();
    final items = await db.customSelect(
      'SELECT product_name,qty,unit_price,tax_rate,line_total FROM invoice_items WHERE invoice_id=?',
      variables: [Variable.withInt(invoiceId)],
    ).get();
    final data = invoice.data;
    final doc = pw.Document();
    final width = thermal80mm ? 80 * PdfPageFormat.mm : PdfPageFormat.a4.width;
    final format = thermal80mm
        ? PdfPageFormat(width, (180 + items.length * 14) * PdfPageFormat.mm, marginAll: 4 * PdfPageFormat.mm)
        : PdfPageFormat.a4;
    doc.addPage(pw.Page(pageFormat: format, build: (context) {
      final compact = thermal80mm;
      return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Center(child: pw.Text('${data['business_name'] ?? 'Business'}', style: pw.TextStyle(fontSize: compact ? 12 : 20, fontWeight: pw.FontWeight.bold))),
        if ('${data['business_address'] ?? ''}'.isNotEmpty) pw.Center(child: pw.Text('${data['business_address']}')),
        if ('${data['business_mobile'] ?? ''}'.isNotEmpty) pw.Center(child: pw.Text('Mobile: ${data['business_mobile']}')),
        if ('${data['business_gstin'] ?? ''}'.isNotEmpty) pw.Center(child: pw.Text('GSTIN: ${data['business_gstin']}')),
        pw.Divider(),
        pw.Text('TAX INVOICE', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        pw.Text('Invoice: ${data['invoice_no']}'),
        pw.Text('Date: ${data['created_at']}'),
        if (data['customer_name'] != null) pw.Text('Customer: ${data['customer_name']}'),
        if (data['customer_mobile'] != null) pw.Text('Mobile: ${data['customer_mobile']}'),
        pw.Divider(),
        pw.Table.fromTextArray(
          headers: ['Item', 'Qty', 'Rate', 'GST', 'Amount'],
          data: [for (final row in items) [
            '${row.data['product_name']}', '${row.data['qty']}',
            '₹${row.data['unit_price']}', '${row.data['tax_rate']}%',
            '₹${row.data['line_total']}',
          ]],
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: compact ? 7 : 9),
          cellStyle: pw.TextStyle(fontSize: compact ? 7 : 9),
          cellPadding: pw.EdgeInsets.all(compact ? 2 : 5),
        ),
        pw.Divider(),
        _amountRow('Subtotal', data['subtotal']),
        _amountRow('Discount', data['discount']),
        _amountRow('Tax', data['tax']),
        _amountRow('Grand Total', data['total'], bold: true),
        _amountRow('Payment Method', data['payment_method']),
        pw.SizedBox(height: 12),
        pw.Center(child: pw.Text('Thank you for your business!')),
      ]);
    }));
    await Printing.layoutPdf(onLayout: (_) async => doc.save(), name: 'Invoice-${data['invoice_no']}', format: format);
  }

  pw.Widget _amountRow(String label, Object? value, {bool bold = false}) => pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(label, style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
      pw.Text(value is num ? '₹${value.toStringAsFixed(2)}' : '${value ?? ''}',
        style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
    ],
  );
}
