import 'package:flutter_test/flutter_test.dart';
import 'package:universal_billing/features/billing/domain/tax_calculator.dart';

void main() {
  test('exclusive GST splits CGST and SGST', () {
    final r = TaxCalculator.calculate(quantity: 2, unitPrice: 100, gstRate: 18);
    expect(r.taxable, 200);
    expect(r.cgst, 18);
    expect(r.sgst, 18);
    expect(r.igst, 0);
    expect(r.grandTotal, 236);
  });
  test('interstate tax uses IGST only', () {
    final r = TaxCalculator.calculate(quantity: 1, unitPrice: 100, gstRate: 18, interState: true);
    expect(r.igst, 18);
    expect(r.cgst, 0);
    expect(r.sgst, 0);
  });
  test('inclusive GST extracts tax from selling price', () {
    final r = TaxCalculator.calculate(quantity: 1, unitPrice: 118, gstRate: 18, inclusive: true);
    expect(r.taxable, 100);
    expect(r.totalTax, 18);
    expect(r.grandTotal, 118);
  });
  test('discount is applied before tax', () {
    final r = TaxCalculator.calculate(quantity: 1, unitPrice: 100, gstRate: 5, discountAmount: 10);
    expect(r.taxable, 90);
    expect(r.grandTotal, 94.5);
  });
}
