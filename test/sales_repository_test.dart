import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:universal_billing/core/database/app_database.dart';
import 'package:universal_billing/features/billing/data/sales_repository.dart';
import 'helpers.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = newMemoryDb());
  tearDown(() => db.close());

  test('sale posts invoice, partial payment, stock movement and balanced ledger', () async {
    await db.customStatement("INSERT INTO products(name,code,barcode,price,cost,gst_rate,stock) VALUES('Rice','R1','890001',100,80,5,10)");
    final id = (await db.customSelect('SELECT id FROM products').getSingle()).data['id'] as int;
    final result = await SalesRepository(db).createSale(
      lines: [SaleLine(productId:id,name:'Rice',quantity:2,unitPrice:100,gstRate:5)],
      payments: const {'UPI':100},
    );
    expect(result.total, 210);
    expect(result.paid, 100);
    expect(result.balance, 110);
    final stock = (await db.customSelect('SELECT stock FROM products WHERE id=?', variables: [Variable.withInt(id)]).getSingle()).data['stock'];
    expect(stock, 8);
    final status = (await db.customSelect('SELECT status FROM invoices WHERE id=?', variables: [Variable.withInt(result.invoiceId)]).getSingle()).data['status'];
    expect(status, 'PARTIAL');
    final ledger = await db.customSelect('SELECT COALESCE(SUM(debit),0) AS debit,COALESCE(SUM(credit),0) AS credit FROM ledger_entries WHERE reference_id=?', variables: [Variable.withInt(result.invoiceId)]).getSingle();
    expect((ledger.data['debit'] as num).toDouble(), (ledger.data['credit'] as num).toDouble());
  });

  test('sale rolls back if stock is insufficient', () async {
    await db.customStatement("INSERT INTO products(name,code,price,gst_rate,stock) VALUES('Soap','S1',20,0,1)");
    final id = (await db.customSelect('SELECT id FROM products').getSingle()).data['id'] as int;
    await expectLater(SalesRepository(db).createSale(
      lines: [SaleLine(productId:id,name:'Soap',quantity:2,unitPrice:20,gstRate:0)],
      payments: const {'CASH':40},
    ), throwsA(isA<StateError>()));
    final invoices = await db.customSelect('SELECT COUNT(*) AS n FROM invoices').getSingle();
    expect(invoices.data['n'], 0);
    final stock = await db.customSelect('SELECT stock FROM products WHERE id=?', variables: [Variable.withInt(id)]).getSingle();
    expect(stock.data['stock'], 1);
  });
}
