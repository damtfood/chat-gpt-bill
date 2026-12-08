import 'package:drift/drift.dart';
import '../../../core/database/app_database.dart';
import '../domain/tax_calculator.dart';

class SaleLine {
  const SaleLine({required this.productId, required this.name,
    required this.quantity, required this.unitPrice, required this.gstRate,
    this.discount = 0});
  final int productId;
  final String name;
  final double quantity;
  final double unitPrice;
  final double gstRate;
  final double discount;
}

class SaleResult {
  const SaleResult({required this.invoiceId, required this.invoiceNumber,
    required this.subtotal, required this.tax, required this.total,
    required this.paid, required this.balance});
  final int invoiceId;
  final String invoiceNumber;
  final double subtotal;
  final double tax;
  final double total;
  final double paid;
  final double balance;
}

/// Transactional sales workflow: invoice, items, payments and stock movement
/// are committed together or rolled back together.
class SalesRepository {
  SalesRepository(this.db);
  final AppDatabase db;

  Future<SaleResult> createSale({required List<SaleLine> lines,
    int? customerId, required Map<String, double> payments,
    double billDiscount = 0, bool interState = false,
    bool allowNegativeStock = false}) async {
    if (lines.isEmpty) throw ArgumentError('Add at least one product.');
    if (payments.values.any((v) => v < 0)) throw ArgumentError('Payment cannot be negative.');
    final totals = lines.map((line) => TaxCalculator.calculate(
      quantity: line.quantity, unitPrice: line.unitPrice,
      gstRate: line.gstRate, discountAmount: line.discount,
      interState: interState,
    )).toList();
    final subtotal = totals.fold<double>(0, (s, t) => s + t.taxable);
    final tax = totals.fold<double>(0, (s, t) => s + t.totalTax);
    final total = TaxCalculator.money((subtotal + tax - billDiscount).clamp(0, double.infinity));
    final paid = TaxCalculator.money(payments.values.fold<double>(0, (s, v) => s + v));
    if (paid - total > 0.01) throw ArgumentError('Payment exceeds invoice total.');

    return db.transaction(() async {
      for (final line in lines) {
        final row = await db.customSelect('SELECT stock, active, cost FROM products WHERE id = ?',
          variables: [Variable.withInt(line.productId)]).getSingleOrNull();
        if (row == null || row.data['active'] != 1) {
          throw StateError('Product ${line.name} is unavailable.');
        }
        final stock = (row.data['stock'] as num).toDouble();
        if (!allowNegativeStock && stock + 0.000001 < line.quantity) {
          throw StateError('Insufficient stock for ${line.name}. Available: $stock');
        }
      }
      final latest = await db.customSelect('SELECT next_invoice_number, invoice_prefix FROM business_settings WHERE id=1').getSingleOrNull();
      var number = (latest?.data['next_invoice_number'] as int?) ?? 1;
      final prefix = (latest?.data['invoice_prefix'] as String?) ?? 'INV';
      // The stored counter can fall behind (settings saved with an old value,
      // restored backup...). Skip any number that is already used.
      var invoiceNo = '';
      while (true) {
        invoiceNo = '$prefix-${DateTime.now().year}-${number.toString().padLeft(5, '0')}';
        final used = await db.customSelect('SELECT 1 AS x FROM invoices WHERE invoice_no = ? LIMIT 1',
          variables: [Variable.withString(invoiceNo)]).getSingleOrNull();
        if (used == null) break;
        number++;
      }
      await db.customStatement('UPDATE business_settings SET next_invoice_number = ? WHERE id=1', [number + 1]);
      final status = paid + 0.009 >= total ? 'PAID' : paid > 0 ? 'PARTIAL' : 'DUE';
      await db.customStatement('INSERT INTO invoices(invoice_no,customer_id,subtotal,discount,tax,total,payment_method,status) VALUES(?,?,?,?,?,?,?,?)',
        [invoiceNo, customerId, subtotal, billDiscount, tax, total,
          payments.keys.join('+'), status]);
      final invoiceId = (await db.customSelect('SELECT last_insert_rowid() AS id').getSingle()).data['id'] as int;
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        final lineTotal = TaxCalculator.money(totals[i].grandTotal);
        final productCost = (await db.customSelect('SELECT cost FROM products WHERE id=?', variables:[Variable.withInt(line.productId)]).getSingle()).data['cost'] as num;
        await db.customStatement('INSERT INTO invoice_items(invoice_id,product_id,product_name,qty,unit_price,cost_price,tax_rate,line_total) VALUES(?,?,?,?,?,?,?,?)',
          [invoiceId, line.productId, line.name, line.quantity, line.unitPrice, productCost, line.gstRate, lineTotal]);
        await db.customStatement('UPDATE products SET stock = stock - ? WHERE id = ?', [line.quantity, line.productId]);
        await db.customStatement('INSERT INTO stock_movements(product_id,movement_type,quantity,reference) VALUES(?,?,?,?)',
          [line.productId, 'SALE', -line.quantity, invoiceNo]);
        final cogs = TaxCalculator.money(line.quantity * productCost.toDouble());
        if (cogs > 0) {
          await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)', ['Cost of Goods Sold', cogs, 0, 'SALE', invoiceId, 'Cost of sold goods for $invoiceNo']);
          await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)', ['Inventory', 0, cogs, 'SALE', invoiceId, 'Inventory cost issued for $invoiceNo']);
        }
      }
      for (final payment in payments.entries.where((e) => e.value > 0)) {
        await db.customStatement('INSERT INTO payments(invoice_id,method,amount) VALUES(?,?,?)', [invoiceId, payment.key, payment.value]);
        await db.customStatement('INSERT INTO payment_allocations(invoice_id,method,amount) VALUES(?,?,?)', [invoiceId, payment.key, payment.value]);
      }
      // Basic double-entry posting: debit the received amount and receivable balance;
      // credit sales and GST liability. These entries remain traceable to invoice.
      if (paid > 0) {
        await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',
        ['Cash/Bank', paid, 0, 'SALE', invoiceId, 'Payment received for $invoiceNo']);
      }
      if (total - paid > 0.009) {
        await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',
        ['Customer Receivable', total - paid, 0, 'SALE', invoiceId, 'Outstanding for $invoiceNo']);
      }
      await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',
        ['Sales Revenue', 0, subtotal - billDiscount, 'SALE', invoiceId, 'Sales for $invoiceNo']);
      if (tax > 0) {
        await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',
        ['GST Payable', 0, tax, 'SALE', invoiceId, 'GST for $invoiceNo']);
      }
      return SaleResult(invoiceId: invoiceId, invoiceNumber: invoiceNo,
        subtotal: subtotal, tax: tax, total: total, paid: paid,
        balance: TaxCalculator.money(total - paid));
    });
  }
}
