# Phase 5 — Accounting, Reports and Exports

## Accounting
Implement a double-entry ledger. Every posted business transaction must produce balanced debit/credit entries. Do not treat invoice value and payment collection as the same event.

- Chart of accounts
- Cash and bank accounts
- Receipt/payment/journal vouchers
- Cash book, bank book and day book
- Customer receivables and supplier payables
- Trial balance, profit & loss and balance sheet
- Expense and other-income entries
- Opening balances and financial-year controls

## Reports
Daily/monthly/yearly sales, purchases, gross margin, product/category sales, customer/supplier statements, stock valuation, stock movement, low-stock, expiry, returns, cancelled invoices, payment-mode collection, outstanding, expenses and GST summaries.

## Exports
CSV and XLSX for data analysis; PDF for statements and printable reports. Apply date, branch, category, customer, supplier and payment filters. Large exports should not freeze the POS UI.

## Acceptance tests
Every posted voucher balances; customer/supplier control accounts reconcile; report totals match source transactions; date boundaries and returns are handled consistently; exports match filtered on-screen results.
