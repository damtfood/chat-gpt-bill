# Phase 4 — Purchase, Supplier and Returns

## Purchase
- Supplier master and supplier ledger.
- Purchase order, goods receipt and purchase invoice.
- Item-level cost, discount, tax, freight and additional charges.
- Partial/full supplier payments and payable balance.
- Purchase return linked to original purchase.
- Barcode assignment during receiving and label printing.

## Sales returns and exchanges
- Full/partial return linked to original finalized invoice.
- Return reason, condition, restock decision and refund method.
- Credit note and refund record.
- Exchange workflow that records returned items and replacement sale separately.
- Prevent returning more quantity than was sold, less prior returns.

## Acceptance tests
Verify purchase receipt increases stock once, purchase return decreases stock, supplier payable reconciles, customer return respects sold quantity, refunds reconcile to payment records and every document has an audit trail.
