# Phase 2 — Products, Barcode and Inventory

## Modules
1. Product CRUD: name, SKU, product code, category, subcategory, brand, HSN, tax rate, purchase price, retail/wholesale price, MRP, unit, reorder level, image path, active state.
2. Units: PCS, KG, G, LTR, ML, BOX, PACKET, METER, FEET, BUNDLE, DOZEN; configurable conversion factors with validation.
3. Barcode registry: one product may have multiple unique barcode values; support Code 128, EAN-13 validation and QR payloads. Never silently accept duplicate barcode values.
4. Barcode label designer: label dimensions, barcode type, product name, SKU, MRP and quantity; preview and print.
5. Stock ledger: opening, purchase receipt, sale issue, customer return, supplier return, adjustment, damage and transfer movements.
6. Warehouses/godowns and stock transfer.
7. Batch/expiry and serial-number tracking as optional product tracking modes.

## Scanner behavior
- USB/Bluetooth HID scanners behave like keyboard input. Provide a focused scan input, configurable suffix/Enter handling, debounce and duplicate-scan protection.
- Camera scan is an Android feature; request camera permission only when used.
- Scan match adds the item to the active cart or opens a clear not-found dialog.
- Repeated scan increments quantity by the configured scan quantity; it must not create duplicate cart rows for the same product/variant/price/tax combination.
- Provide manual product search as fallback.

## Data integrity
- Store quantities in a precise numeric representation; avoid floating-point stock arithmetic.
- Every stock change creates an immutable stock movement with source document reference, user, timestamp and reason.
- Current stock is derived/maintained transactionally and reconciled against movement history.
- Negative stock is blocked unless explicitly enabled by an authorized admin.

## Acceptance tests
- Create/edit/deactivate product.
- Reject duplicate barcode.
- Scan known/unknown/repeated barcode.
- Validate unit conversion and decimal quantities.
- Verify stock movement after each supported operation.
- Verify stock ledger totals and transfer between warehouses.
