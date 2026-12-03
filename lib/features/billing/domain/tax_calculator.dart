/// Deterministic Indian GST calculations used by billing and reports.
class TaxBreakdown {
  const TaxBreakdown({required this.taxable, required this.discount,
    required this.cgst, required this.sgst, required this.igst,
    required this.totalTax, required this.grandTotal});
  final double taxable;
  final double discount;
  final double cgst;
  final double sgst;
  final double igst;
  final double totalTax;
  final double grandTotal;
}

class TaxCalculator {
  static double money(double value) => double.parse(value.toStringAsFixed(2));

  /// [unitPrice] is the price per unit before/after tax according to [inclusive].
  /// [interState] selects IGST; otherwise tax is split equally into CGST/SGST.
  static TaxBreakdown calculate({required double quantity,
    required double unitPrice, required double gstRate,
    double discountAmount = 0, bool inclusive = false,
    bool interState = false}) {
    if (quantity < 0 || unitPrice < 0 || gstRate < 0 || discountAmount < 0) {
      throw ArgumentError('Quantity, price, tax and discount cannot be negative.');
    }
    final entered = quantity * unitPrice;
    final discount = discountAmount.clamp(0, entered).toDouble();
    final afterDiscount = entered - discount;
    final taxable = inclusive && gstRate > 0
        ? afterDiscount / (1 + gstRate / 100)
        : afterDiscount;
    final tax = inclusive ? afterDiscount - taxable : taxable * gstRate / 100;
    final roundedTaxable = money(taxable);
    final roundedTax = money(tax);
    final cgst = interState ? 0.0 : money(roundedTax / 2);
    final sgst = interState ? 0.0 : money(roundedTax - cgst);
    final igst = interState ? roundedTax : 0.0;
    return TaxBreakdown(
      taxable: roundedTaxable,
      discount: money(discount),
      cgst: cgst,
      sgst: sgst,
      igst: igst,
      totalTax: roundedTax,
      grandTotal: money(roundedTaxable + roundedTax),
    );
  }
}
