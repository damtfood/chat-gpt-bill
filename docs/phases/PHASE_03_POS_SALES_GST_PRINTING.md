# Phase 3 — POS Sales, GST and Invoice Printing

## POS screen
- Search by name, SKU, product code or barcode.
- Category shortcuts, favourites and recent products.
- Cart rows: item, unit, quantity, rate, discount, tax, line total.
- Customer selection and walk-in customer.
- Hold/resume cart; multiple parked carts.
- Keyboard-first workflow and continuous barcode scanning.

## Invoice types
Tax invoice, non-GST cash memo, estimate, quotation, proforma invoice, delivery challan and sales order. Draft documents must not affect finalized sales, stock or financial reports.

## Tax calculation
- Configure GST rate per product and place of supply.
- Calculate taxable value after eligible discounts.
- Split intra-state tax into CGST/SGST; use IGST for inter-state supply.
- Support inclusive and exclusive tax pricing.
- Use decimal-safe arithmetic and a single rounding policy.
- Store invoice-time snapshots of product name, HSN, tax rate, price and customer details so later master-data edits do not rewrite old invoices.
- Treat GST compliance rules as configurable and verify current legal requirements before production use.

## Payments
Cash, UPI, card, bank transfer, credit and split payments. Store each payment as a separate allocation. Partial payment leaves an accurate receivable balance.

## Invoice lifecycle
Draft → Finalized → Partially paid/Paid → Returned or Cancelled by controlled reversal. Unique invoice numbering must be allocated transactionally. Do not delete finalized invoices; use credit notes/reversal records and audit trail.

## Printing
- 58mm and 80mm ESC/POS receipts.
- A4 PDF invoice.
- Business logo, contact/GSTIN, invoice number/date, customer, item/tax breakdown, payment and footer.
- Printer selection, test print and reprint history.

## Acceptance tests
Test tax-inclusive/exclusive calculations, CGST/SGST/IGST cases, discounts, split payments, partial payments, invoice numbering under rapid clicks, held carts, stock deduction and print/PDF output.
