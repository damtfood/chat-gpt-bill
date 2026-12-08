import 'package:drift/drift.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format/date_format.dart';
import 'invoice_branding.dart';
import 'pdf_text.dart';

/// Prints an invoice using the bill model chosen in Settings:
///  * `standard` - narrow thermal receipt (58 / 80 mm)
///  * `challan`  - A4 boxed bill in the VB Civil challan style
class InvoicePrintService {
  InvoicePrintService(this.db);
  final AppDatabase db;

  static const _ink = PdfColor.fromInt(0xFF1F2937);
  static const _red = PdfColor.fromInt(0xFFC0272D);
  static const _grey = PdfColor.fromInt(0xFF6B7280);

  Future<void> printInvoice(int invoiceId, {String? template}) async {
    final invoice = await db.customSelect('''
      SELECT i.*, c.name AS customer_name, c.mobile AS customer_mobile,
        c.address AS customer_address, c.gstin AS customer_gstin,
        b.business_name, b.address AS business_address, b.mobile AS business_mobile,
        b.gstin AS business_gstin, b.email AS business_email,
        b.invoice_template AS template, b.thermal_printer_width AS thermal_width,
        COALESCE((SELECT SUM(p.amount) FROM payments p WHERE p.invoice_id=i.id),0) AS paid
      FROM invoices i
      LEFT JOIN customers c ON c.id=i.customer_id
      CROSS JOIN business_settings b
      WHERE i.id=? AND b.id=1
    ''', variables: [Variable.withInt(invoiceId)]).getSingle();
    final items = await db.customSelect(
      'SELECT product_name,qty,unit_price,tax_rate,line_total FROM invoice_items WHERE invoice_id=? ORDER BY id',
      variables: [Variable.withInt(invoiceId)],
    ).get();
    final data = invoice.data;
    final model = template ?? '${data['template'] ?? 'standard'}';
    final fonts = await PdfFonts.load();
    final branding = InvoiceBranding(db);
    pw.MemoryImage? logo;
    try {
      final bytes = await branding.loadLogo();
      if (bytes != null) logo = pw.MemoryImage(bytes);
    } catch (_) {
      logo = null; // unreadable image: print the bill without a logo
    }
    final footer = (await branding.loadFooter()).trim();
    final text = PdfText(fonts);
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold),
    );
    late final PdfPageFormat format;
    if (model == 'challan') {
      format = PdfPageFormat.a4;
      await _addChallan(doc, text, data, items, format, logo, footer);
    } else {
      final mm = (data['thermal_width'] as num?)?.toInt() == 58 ? 58 : 80;
      format = PdfPageFormat(mm * PdfPageFormat.mm, 400 * PdfPageFormat.mm,
          marginAll: 3 * PdfPageFormat.mm);
      await _addReceipt(doc, text, data, items, format, mm, logo, footer);
    }
    await Printing.layoutPdf(
      onLayout: (_) async => doc.save(),
      name: 'Invoice-${data['invoice_no']}',
      format: format,
    );
  }

  // ---------------------------------------------------------------- helpers

  String _money(Object? v) =>
      '₹${((v as num?) ?? 0).toDouble().toStringAsFixed(2)}';

  String _qty(Object? v) {
    final n = ((v as num?) ?? 0).toDouble();
    return n == n.roundToDouble() ? n.toInt().toString() : n.toString();
  }

  DateTime? _created(Object? v) {
    final s = '${v ?? ''}'.trim();
    if (s.isEmpty) return null;
    final hasZone = s.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(s);
    return DateTime.tryParse(hasZone ? s : '${s.replaceFirst(' ', 'T')}Z')
        ?.toLocal();
  }

  String _dateOnly(Object? v) {
    final d = _created(v);
    if (d == null) return '${v ?? ''}';
    return '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';
  }

  String _dateTime(Object? v) {
    final d = _created(v);
    return d == null ? '${v ?? ''}' : formatDateTime(d);
  }

  // --------------------------------------------------- model 1: thermal bill

  Future<void> _addReceipt(pw.Document doc, PdfText t, Map<String, Object?> d,
      List<QueryRow> items, PdfPageFormat format, int mm,
      pw.MemoryImage? logo, String footer) async {
    final compact = mm == 58;
    final base = compact ? 7.0 : 8.5;
    final contentWidth = format.availableWidth;
    final w = <pw.Widget>[];

    Future<void> centered(String s, {double? size, bool bold = false}) async {
      if (s.trim().isEmpty) return;
      w.add(pw.Center(
          child: await t(s,
              size: size ?? base, bold: bold, maxWidth: contentWidth)));
    }

    if (logo != null) {
      w.add(pw.Center(
          child: pw.Image(logo,
              height: compact ? 34 : 48, fit: pw.BoxFit.contain)));
      w.add(pw.SizedBox(height: 4));
    }
    await centered('${d['business_name'] ?? 'Business'}',
        size: compact ? 11 : 14, bold: true);
    await centered('${d['business_address'] ?? ''}');
    if ('${d['business_mobile'] ?? ''}'.isNotEmpty) {
      await centered('Mobile: ${d['business_mobile']}');
    }
    if ('${d['business_gstin'] ?? ''}'.isNotEmpty) {
      await centered('GSTIN: ${d['business_gstin']}');
    }
    w.add(pw.Divider(thickness: 0.6));
    w.add(await t('TAX INVOICE', size: base + 1, bold: true));
    w.add(await t('Invoice: ${d['invoice_no']}', size: base));
    w.add(await t('Date: ${_dateTime(d['created_at'])}', size: base));
    if (d['customer_name'] != null) {
      w.add(await t('Customer: ${d['customer_name']}',
          size: base, maxWidth: contentWidth));
    }
    if ('${d['customer_mobile'] ?? ''}'.isNotEmpty) {
      w.add(await t('Mobile: ${d['customer_mobile']}', size: base));
    }
    if ('${d['customer_address'] ?? ''}'.trim().isNotEmpty) {
      w.add(await t('Address: ${d['customer_address']}',
          size: base, maxWidth: contentWidth));
    }
    if ('${d['customer_gstin'] ?? ''}'.trim().isNotEmpty) {
      w.add(await t('Customer GSTIN: ${d['customer_gstin']}', size: base));
    }
    w.add(pw.Divider(thickness: 0.6));

    final rows = <pw.TableRow>[
      pw.TableRow(children: [
        await t('Item', size: base, bold: true),
        pw.Align(
            alignment: pw.Alignment.centerRight,
            child: await t('Qty', size: base, bold: true)),
        pw.Align(
            alignment: pw.Alignment.centerRight,
            child: await t('Rate', size: base, bold: true)),
        pw.Align(
            alignment: pw.Alignment.centerRight,
            child: await t('Amount', size: base, bold: true)),
      ]),
    ];
    final nameWidth = contentWidth * 0.40;
    for (final row in items) {
      final gst = ((row.data['tax_rate'] as num?) ?? 0).toDouble();
      rows.add(pw.TableRow(
        verticalAlignment: pw.TableCellVerticalAlignment.top,
        children: [
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            await t('${row.data['product_name']}',
                size: base, maxWidth: nameWidth),
            if (gst > 0) await t('GST $gst%', size: base - 1.5, color: _grey),
          ]),
          pw.Align(
              alignment: pw.Alignment.centerRight,
              child: await t(_qty(row.data['qty']), size: base)),
          pw.Align(
              alignment: pw.Alignment.centerRight,
              child: await t(_money(row.data['unit_price']), size: base)),
          pw.Align(
              alignment: pw.Alignment.centerRight,
              child: await t(_money(row.data['line_total']), size: base)),
        ],
      ));
    }
    w.add(pw.Table(
      columnWidths: {
        0: const pw.FlexColumnWidth(2.6),
        1: const pw.FlexColumnWidth(0.9),
        2: const pw.FlexColumnWidth(1.5),
        3: const pw.FlexColumnWidth(1.7),
      },
      children: rows,
    ));
    w.add(pw.Divider(thickness: 0.6));

    Future<pw.Widget> amount(String label, String value,
            {bool bold = false, double? size}) async =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 1),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              await t(label, size: size ?? base, bold: bold),
              await t(value, size: size ?? base, bold: bold),
            ],
          ),
        );

    final discount = ((d['discount'] as num?) ?? 0).toDouble();
    final tax = ((d['tax'] as num?) ?? 0).toDouble();
    final total = ((d['total'] as num?) ?? 0).toDouble();
    final paid = ((d['paid'] as num?) ?? 0).toDouble();
    w.add(await amount('Subtotal', _money(d['subtotal'])));
    if (discount > 0) w.add(await amount('Discount', _money(discount)));
    if (tax > 0) w.add(await amount('Tax', _money(tax)));
    w.add(await amount('Grand Total', _money(total),
        bold: true, size: base + 2));
    w.add(await amount('Payment Method', '${d['payment_method'] ?? ''}'));
    if (total - paid > 0.009) {
      w.add(await amount('Paid', _money(paid)));
      w.add(await amount('Balance Due', _money(total - paid), bold: true));
    }
    w.add(pw.SizedBox(height: 10));
    w.add(pw.Center(
        child: await t(footer.isEmpty ? 'Thank you for your business!' : footer,
            size: base, maxWidth: contentWidth)));

    doc.addPage(pw.MultiPage(
      pageFormat: format,
      build: (context) => w,
    ));
  }

  // ----------------------------------------------- model 2: A4 challan bill

  Future<void> _addChallan(pw.Document doc, PdfText t, Map<String, Object?> d,
      List<QueryRow> items, PdfPageFormat format,
      pw.MemoryImage? logo, String footer) async {
    const pagePad = 28.0;
    final fullWidth = format.width - pagePad * 2;
    const snoW = 38.0, qtyW = 78.0, amtW = 105.0;
    final descW = fullWidth - snoW - qtyW - amtW;
    const rowH = 26.0;
    final businessName = '${d['business_name'] ?? 'Business'}'.trim();
    final w = <pw.Widget>[];

    // ---- header
    final mobiles = '${d['business_mobile'] ?? ''}'
        .split(RegExp(r'[,/;]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final headerCenter = <pw.Widget>[
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _ink, width: 0.7),
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: await t('விலைப்பட்டியல் / INVOICE', size: 9),
      ),
      pw.SizedBox(height: 4),
      await t(businessName,
          size: businessName.length > 26 ? 18 : 26,
          bold: true,
          maxWidth: fullWidth - 230),
      if ('${d['business_address'] ?? ''}'.trim().isNotEmpty)
        await t('${d['business_address']}'.trim(),
            size: 9, maxWidth: fullWidth - 230),
      if ('${d['business_gstin'] ?? ''}'.trim().isNotEmpty)
        await t('GSTIN: ${d['business_gstin']}', size: 9, bold: true),
      if ('${d['business_email'] ?? ''}'.trim().isNotEmpty)
        await t('${d['business_email']}'.trim(), size: 8.5, color: _grey),
    ];
    w.add(pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      if (logo != null)
        pw.SizedBox(
          width: 84,
          height: 84,
          child: pw.Image(logo, fit: pw.BoxFit.contain),
        ),
      pw.Expanded(
          child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: headerCenter)),
      pw.SizedBox(
        width: 120,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            if (mobiles.isNotEmpty) await t('Cell : ${mobiles.first}', size: 11, bold: true),
            for (final m in mobiles.skip(1)) await t(m, size: 11, bold: true),
          ],
        ),
      ),
    ]));
    w.add(pw.SizedBox(height: 14));

    // ---- number and date
    w.add(pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.Row(children: [
          await t('No. ', size: 13),
          await t('${d['invoice_no']}', size: 14, bold: true, color: _red),
        ]),
        pw.Row(children: [
          await t('Date : ', size: 10),
          await t(_dateOnly(d['created_at']), size: 10, bold: true),
        ]),
      ],
    ));
    w.add(pw.SizedBox(height: 6));

    // ---- To / payment box
    Future<pw.Widget> field(String label, String value, double width) async =>
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 8),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            await t('$label ', size: 11),
            pw.Expanded(
              child: pw.Container(
                padding: const pw.EdgeInsets.only(bottom: 1),
                decoration: pw.BoxDecoration(
                  border: pw.Border(
                      bottom: pw.BorderSide(color: _grey, width: 0.5)),
                ),
                child: await t(value, size: 11, bold: true, maxWidth: width),
              ),
            ),
          ]),
        );
    final half = fullWidth / 2 - 22;
    final status = '${d['status'] ?? ''}';
    w.add(pw.Container(
      decoration: pw.BoxDecoration(border: pw.Border.all(color: _ink, width: 1.2)),
      child: pw.SizedBox(
        height: 112,
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  await field('To.', '${d['customer_name'] ?? ''}', half),
                  await field('Address', '${d['customer_address'] ?? ''}', half),
                  await field('Phone No', '${d['customer_mobile'] ?? ''}', half),
                ],
              ),
            ),
          ),
          pw.Container(width: 1.2, color: _ink),
          pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  await field('GSTIN', '${d['customer_gstin'] ?? ''}', half),
                  await field('Payment', '${d['payment_method'] ?? ''}', half),
                  await field('Status', status, half),
                ],
              ),
            ),
          ),
        ]),
      ),
    ));

    // ---- items table
    Future<pw.Widget> cell(String s,
            {double size = 10,
            bool bold = false,
            pw.Alignment align = pw.Alignment.center,
            double? maxWidth,
            PdfColor color = PdfColors.black}) async =>
        pw.Container(
          alignment: align,
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          constraints: const pw.BoxConstraints(minHeight: rowH),
          child: await t(s, size: size, bold: bold, maxWidth: maxWidth, color: color),
        );
    Future<pw.Widget> blank() async => pw.Container(height: rowH);

    final rows = <pw.TableRow>[
      pw.TableRow(children: [
        await cell('வ.எண்.', bold: true, size: 10.5),
        await cell('எண்ணிக்கை', bold: true, size: 10.5),
        await cell('விவரம்', bold: true, size: 10.5),
        await cell('தொகை', bold: true, size: 10.5),
      ]),
    ];
    var n = 0;
    for (final row in items) {
      n++;
      final gst = ((row.data['tax_rate'] as num?) ?? 0).toDouble();
      final sub = '${_money(row.data['unit_price'])} each'
          '${gst > 0 ? ' · GST $gst%' : ''}';
      rows.add(pw.TableRow(children: [
        await cell('$n', bold: true, size: 11),
        await cell(_qty(row.data['qty']), bold: true, size: 11),
        pw.Container(
          alignment: pw.Alignment.centerLeft,
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          constraints: const pw.BoxConstraints(minHeight: rowH),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            await t('${row.data['product_name']}',
                size: 10.5, bold: true, maxWidth: descW - 12),
            await t(sub, size: 7.5, color: _grey),
          ]),
        ),
        await cell(_money(row.data['line_total']),
            bold: true, size: 11, align: pw.Alignment.centerRight),
      ]));
    }
    for (var i = items.length; i < 14; i++) {
      rows.add(pw.TableRow(
          children: [await blank(), await blank(), await blank(), await blank()]));
    }

    final discount = ((d['discount'] as num?) ?? 0).toDouble();
    final tax = ((d['tax'] as num?) ?? 0).toDouble();
    final total = ((d['total'] as num?) ?? 0).toDouble();
    final paid = ((d['paid'] as num?) ?? 0).toDouble();
    Future<void> summary(String label, double value,
        {bool big = false, PdfColor color = PdfColors.black}) async {
      rows.add(pw.TableRow(children: [
        await blank(),
        await blank(),
        await cell(label,
            size: big ? 13 : 11,
            bold: true,
            align: pw.Alignment.centerLeft,
            color: color),
        await cell(_money(value),
            size: big ? 13 : 11,
            bold: true,
            align: pw.Alignment.centerRight,
            color: color),
      ]));
    }

    await summary('துணை மொத்தம் :', ((d['subtotal'] as num?) ?? 0).toDouble());
    if (discount > 0) await summary('தள்ளுபடி :', discount);
    if (tax > 0) await summary('ஜிஎஸ்டி (GST) :', tax);
    await summary('மொத்த தொகை :', total, big: true);
    if (total - paid > 0.009) {
      await summary('செலுத்திய தொகை :', paid);
      await summary('மீதம் :', total - paid, color: _red);
    }

    w.add(pw.Table(
      border: pw.TableBorder.all(color: _ink, width: 0.8),
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      columnWidths: {
        0: const pw.FixedColumnWidth(snoW),
        1: const pw.FixedColumnWidth(qtyW),
        2: const pw.FlexColumnWidth(),
        3: const pw.FixedColumnWidth(amtW),
      },
      children: rows,
    ));

    // ---- thanks + signatures
    w.add(pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: _ink, width: 1.2)),
      child: await t(footer.isEmpty ? 'அன்புடைய வாடிக்கையாளர்களே! நன்றி, மீண்டும் வருக.' : footer,
          size: 10.5, bold: true, maxWidth: fullWidth - 20),
    ));
    w.add(pw.Container(
      height: 90,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          left: pw.BorderSide(color: _ink, width: 1.2),
          right: pw.BorderSide(color: _ink, width: 1.2),
          bottom: pw.BorderSide(color: _ink, width: 1.2),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Align(
              alignment: pw.Alignment.topLeft,
              child: await t("Receiver's Signature & Name", size: 10, bold: true)),
          pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Row(children: [
                await t('For : ', size: 10),
                await t(businessName, size: 13, bold: true),
              ]),
              await t('Authorised Signature', size: 10, bold: true),
            ],
          ),
        ],
      ),
    ));

    doc.addPage(pw.MultiPage(
      pageFormat: format,
      margin: const pw.EdgeInsets.all(pagePad),
      build: (context) => w,
    ));
  }
}
