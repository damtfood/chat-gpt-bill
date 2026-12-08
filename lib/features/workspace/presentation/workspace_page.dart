import 'dart:async';

import 'package:drift/drift.dart' as drift;
import 'package:flutter/foundation.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/platform/backup_service.dart';
import '../../../core/security/permissions.dart';
import '../../auth/data/auth_providers.dart';
import '../../billing/data/sales_repository.dart';
import '../../billing/printing/invoice_print_service.dart';
import '../../inventory/data/inventory_repository.dart';

class WorkspacePage extends ConsumerStatefulWidget {
  const WorkspacePage({super.key, required this.module});
  final String module;
  @override
  ConsumerState<WorkspacePage> createState() => _WorkspacePageState();
}

class _WorkspacePageState extends ConsumerState<WorkspacePage> {
  final _search = TextEditingController();
  final _barcode = TextEditingController();
  final _barcodeFocus = FocusNode();
  Timer? _scanTimer;
  Timer? _focusTimer;
  DateTime? _typingStart;
  final List<Map<String, Object?>> _cart = [];
  bool _busy = false;
  String get module => widget.module;

  static const _modules = <String, (String, String)> {
    'products': ('Products & Barcode', 'products'),
    'customers': ('Customers', 'customers'),
    'suppliers': ('Suppliers', 'suppliers'),
    'pos': ('POS Billing', 'pos'),
    'sales': ('Sales History', 'sales'),
    'collections': ('Due Collections', 'collections'),
    'returns': ('Sales Returns', 'returns'),
    'purchases': ('Purchase Entry', 'purchases'),
    'purchase-returns': ('Purchase Returns', 'purchase-returns'),
    'supplier-payments': ('Supplier Payments', 'supplier-payments'),
    'expenses': ('Expenses', 'expenses'),
    'accounts': ('Accounts & Ledger', 'accounts'),
    'reports': ('Business Reports', 'reports'),
    'staff': ('Staff & Users', 'staff'),
    'backup': ('Backup & Data', 'backup'),
    'inventory': ('Inventory', 'inventory'),
  };

  @override
  void initState() {
    super.initState();
    // Keep the barcode box ready so a scanner can be used again and again
    // without clicking the field every time.
    _focusTimer = Timer.periodic(const Duration(milliseconds: 700), (_) {
      if (!mounted || module != 'pos' || _barcodeFocus.hasFocus) return;
      if (ModalRoute.of(context)?.isCurrent != true) return;
      _barcodeFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _scanTimer?.cancel();
    _focusTimer?.cancel();
    _barcodeFocus.dispose();
    _search.dispose();
    _barcode.dispose();
    super.dispose();
  }

  // Scanners type very fast. If the box got 4+ characters at scanner speed and
  // no Enter key arrived, treat it as a finished scan.
  void _onBarcodeChanged(String value) {
    _scanTimer?.cancel();
    if (value.isEmpty) { _typingStart = null; return; }
    _typingStart ??= DateTime.now();
    _scanTimer = Timer(const Duration(milliseconds: 160), () {
      final start = _typingStart;
      final text = _barcode.text.trim();
      if (start == null || text.length < 4) return;
      final typedMs = DateTime.now().difference(start).inMilliseconds - 160;
      if (typedMs / text.length < 40) _scan(text);
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = _modules[module]?.$1 ?? 'Business Module';
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: [
        if (module == 'products' || module == 'customers' || module == 'suppliers' || module == 'expenses')
          IconButton(onPressed: _addRecord, icon: const Icon(Icons.add), tooltip: 'Add new'),
        IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
      ]),
      body: Padding(padding: const EdgeInsets.all(20), child: _content()),
      floatingActionButton: (module == 'products' || module == 'customers' || module == 'suppliers' || module == 'expenses')
          ? FloatingActionButton.extended(onPressed: _addRecord, icon: const Icon(Icons.add), label: const Text('Add New')) : null,
    );
  }

  Widget _content() {
    if (module == 'pos') return _pos();
    if (module == 'sales') return _salesHistory();
    if (module == 'collections') return _collections();
    if (module == 'purchase-returns') return _purchaseReturns();
    if (module == 'supplier-payments') return _supplierPayments();
    if (module == 'returns') return _returns();
    if (module == 'reports') return _reports();
    if (module == 'accounts') return _accounts();
    if (module == 'inventory') return _inventory();
    if (module == 'backup') return _backup();
    if (module == 'purchases') return _purchases();
    if (module == 'staff') return _staff();
    return _records();
  }

  Future<List<Map<String, Object?>>> _query(String sql, [List<drift.Variable<Object>> vars = const []]) async {
    final db = ref.read(appDatabaseProvider);
    final rows = await db.customSelect(sql, variables: vars).get();
    return rows.map((r) => r.data).toList();
  }

  Future<void> _refresh() { setState(() {}); return Future.value(); }

  Widget _records() => FutureBuilder<List<Map<String, Object?>>>(
    key: ValueKey('$module-${_search.text}'), future: _recordQuery(),
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (snap.hasError) return Center(child: Text('Database error: ${snap.error}'));
      final rows = snap.data ?? [];
      return Column(children: [
        TextField(controller: _search, decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search...'), onSubmitted: (_) => setState(() {})),
        const SizedBox(height: 12),
        Expanded(child: rows.isEmpty ? const Center(child: Text('No records yet. Use Add New to create your first record.')) : ListView.separated(
          itemCount: rows.length, separatorBuilder: (_, __) => const Divider(),
          itemBuilder: (_, i) { final r = rows[i]; return ListTile(
            leading: CircleAvatar(child: Icon(module == 'products' ? Icons.inventory_2 : module == 'customers' ? Icons.person : module == 'suppliers' ? Icons.local_shipping : Icons.receipt_long)),
            title: Text('${r['name'] ?? r['title'] ?? 'Record'}'),
            subtitle: Text([r['code'], r['barcode'], r['mobile'], r['gstin'], r['category']].where((x) => x != null && '$x'.isNotEmpty).join(' • ')),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [Text(r['price'] != null ? '₹${r['price']}' : r['amount'] != null ? '₹${r['amount']}' : ''), IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _editRecord(r)), IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: () => _deleteRecord(r))]),
            onTap: () => _editRecord(r),
          ); },
        )),
      ]);
    });

  Future<List<Map<String, Object?>>> _recordQuery() async {
    final q = _search.text.trim();
    final like = '%$q%';
    switch (module) {
      case 'products': return _query('SELECT id,name,code,barcode,category,unit,price,cost,gst_rate,stock,min_stock FROM products WHERE name LIKE ? OR code LIKE ? OR barcode LIKE ? ORDER BY name', [drift.Variable(like),drift.Variable(like),drift.Variable(like)]);
      case 'customers': return _query('SELECT id,name,mobile,address,gstin FROM customers WHERE name LIKE ? OR mobile LIKE ? ORDER BY name',[drift.Variable(like),drift.Variable(like)]);
      case 'suppliers': return _query('SELECT id,name,mobile,address,gstin FROM suppliers WHERE name LIKE ? OR mobile LIKE ? ORDER BY name',[drift.Variable(like),drift.Variable(like)]);
      default: return _query('SELECT id,title,amount,note,created_at FROM expenses WHERE title LIKE ? ORDER BY id DESC',[drift.Variable(like)]);
    }
  }

  Future<void> _addRecord() => _editRecord(null);

  Future<void> _editRecord(Map<String, Object?>? record) async {
    final fields = module == 'products'
        ? (record == null ? ['name','code','barcode','category','unit','price','cost','gst_rate','stock','min_stock'] : ['name','code','barcode','category','unit','price','cost','gst_rate','min_stock'])
        : module == 'customers' || module == 'suppliers'
            ? ['name','mobile','address','gstin'] : ['title','amount','note'];
    final ctrls = <String, TextEditingController>{};
    for (final f in fields) {
      final key = f;
      ctrls[f] = TextEditingController(text: '${record?[key] ?? ''}');
    }
    final isEdit = record != null;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('${isEdit ? 'Edit' : 'Add'} ${module == 'products' ? 'Product' : module == 'customers' ? 'Customer' : module == 'suppliers' ? 'Supplier' : 'Expense'}'),
      content: SizedBox(width: 480, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final f in fields) Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(
          controller: ctrls[f],
          decoration: InputDecoration(labelText: f.replaceAll('_',' ').toUpperCase()),
          keyboardType: ['price','cost','gst_rate','stock','min_stock','amount'].contains(f) ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
        )),
      ]))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('Save'))],
    ));
    if (ok != true) { for (final c in ctrls.values) { c.dispose(); } return; }
    try {
      final db = ref.read(appDatabaseProvider);
      String val(String k) => ctrls[k]!.text.trim();
      double numVal(String k) => double.tryParse(val(k)) ?? 0;
      final id = record?['id'] as int?;
      if (module == 'products') {
        if (val('name').isEmpty) throw ArgumentError('Product name is required.');
        if (isEdit) {
          await db.customStatement('UPDATE products SET name=?,code=?,barcode=?,category=?,unit=?,price=?,cost=?,gst_rate=?,min_stock=? WHERE id=?',
            [val('name'),val('code').isEmpty?null:val('code'),val('barcode').isEmpty?null:val('barcode'),val('category'),val('unit').isEmpty?'PCS':val('unit'),numVal('price'),numVal('cost'),numVal('gst_rate'),numVal('min_stock'),id]);
        } else {
          await db.customStatement('INSERT INTO products(name,code,barcode,category,unit,price,cost,gst_rate,stock,min_stock) VALUES(?,?,?,?,?,?,?,?,?,?)',
            [val('name'),val('code').isEmpty?null:val('code'),val('barcode').isEmpty?null:val('barcode'),val('category'),val('unit').isEmpty?'PCS':val('unit'),numVal('price'),numVal('cost'),numVal('gst_rate'),numVal('stock'),numVal('min_stock')]);
          final newId = (await db.customSelect('SELECT last_insert_rowid() AS id').getSingle()).data['id'];
          if (numVal('stock') != 0) await db.customStatement('INSERT INTO stock_movements(product_id,movement_type,quantity,reference) VALUES(?,?,?,?)',[newId,'OPENING',numVal('stock'),'Opening stock']);
        }
      } else if (module == 'customers' || module == 'suppliers') {
        if (val('name').isEmpty) throw ArgumentError('Name is required.');
        final table = module;
        if (isEdit) {
          await db.customStatement('UPDATE $table SET name=?,mobile=?,address=?,gstin=? WHERE id=?',[val('name'),val('mobile'),val('address'),val('gstin'),id]);
        } else {
          await db.customStatement('INSERT INTO $table(name,mobile,address,gstin) VALUES(?,?,?,?)',[val('name'),val('mobile'),val('address'),val('gstin')]);
        }
      } else {
        if (val('title').isEmpty || numVal('amount') <= 0) throw ArgumentError('Enter expense title and a positive amount.');
        if (isEdit) { await db.customStatement('UPDATE expenses SET title=?,amount=?,note=? WHERE id=?',[val('title'),numVal('amount'),val('note'),id]); }
        else { await db.transaction(() async { await db.customStatement('INSERT INTO expenses(title,amount,note) VALUES(?,?,?)',[val('title'),numVal('amount'),val('note')]); final expenseId=(await db.customSelect('SELECT last_insert_rowid() AS id').getSingle()).data['id']; await db.customStatement('INSERT INTO cash_transactions(type,category,amount,note) VALUES(?,?,?,?)',['EXPENSE','Operating Expense',numVal('amount'),val('title')]); await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',['Expense',numVal('amount'),0,'EXPENSE',expenseId,val('title')]); await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',['Cash/Bank',0,numVal('amount'),'EXPENSE',expenseId,"Payment for ${val('title')}"]); }); }
      }
      if (mounted) { setState(() {}); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(isEdit ? 'Updated successfully' : 'Saved successfully'))); }
    } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Save failed: $e'))); }
    for (final c in ctrls.values) { c.dispose(); }
  }

  Future<void> _deleteRecord(Map<String, Object?> record) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Delete record?'), content: const Text('This action cannot be undone.'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('Delete'))],
    ));
    if (ok != true) return;
    try {
      final table = module == 'products' || module == 'customers' || module == 'suppliers' ? module : 'expenses';
      await ref.read(appDatabaseProvider).customStatement('DELETE FROM $table WHERE id=?',[record['id']]);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Cannot delete a record linked to transactions: $e')));
    }
  }

  Widget _pos() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Card(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [const Icon(Icons.qr_code_scanner), const SizedBox(width: 10), Expanded(child: TextField(controller: _barcode, focusNode: _barcodeFocus, autofocus: true, textInputAction: TextInputAction.done, decoration: const InputDecoration(hintText: 'Scan barcode or enter product code', border: InputBorder.none), onChanged: _onBarcodeChanged, onEditingComplete: () {}, onSubmitted: (v) { _scanTimer?.cancel(); _scan(v); _barcodeFocus.requestFocus(); })) , IconButton(onPressed: _scanButton, icon: const Icon(Icons.search)),
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) IconButton(onPressed: _scanWithCamera, icon: const Icon(Icons.camera_alt), tooltip: 'Scan with camera')]))),
    const SizedBox(height: 10), ListenableBuilder(listenable: _barcodeFocus, builder: (c, _) => Text(_barcodeFocus.hasFocus ? 'Scanner ready - just scan, items are added automatically.' : 'Scanner paused - click the barcode box (it re-activates by itself).', style: TextStyle(color: _barcodeFocus.hasFocus ? Colors.green : Colors.orange, fontSize: 12))),
    const SizedBox(height: 10), Expanded(child: _cart.isEmpty ? const Center(child: Text('Scan a product barcode to begin billing')) : ListView(children: [for(final p in _cart) ListTile(
      title: Text('${p['name']}'),
      subtitle: Text('Available: ${p['stock']} • ₹${p['price']} each'),
      leading: IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: () => setState(() { final i=_cart.indexOf(p); final q=(p['qty'] as int)-1; if(q<=0){_cart.removeAt(i);}else{p['qty']=q;} })),
      trailing: Row(mainAxisSize: MainAxisSize.min,children:[Text('Qty ${p['qty']}  ₹${((p['qty'] as num)*(p['price'] as num)).toStringAsFixed(2)}'),IconButton(icon:const Icon(Icons.add_circle_outline),onPressed:()=>setState(()=>p['qty']=(p['qty'] as int)+1))]),
    )])),
    const Divider(), Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('TOTAL',style: TextStyle(fontSize: 18,fontWeight: FontWeight.bold)), Text('₹${_cartTotalWithTax.toStringAsFixed(2)}',style: const TextStyle(fontSize: 22,fontWeight: FontWeight.bold))]),
    const SizedBox(height: 12), FilledButton.icon(onPressed: _cart.isEmpty || _busy ? null : _checkout, icon: const Icon(Icons.point_of_sale), label: const Text('Complete Cash Sale')),
  ]);
  double get _cartTotalWithTax => _cart.fold(0, (s,p) { final base=(p['qty'] as num)*(p['price'] as num); final rate=(p['gst_rate'] as num?)?.toDouble() ?? 0; return s+base+(base*rate/100); });
  Future<void> _scanButton() => _scan(_barcode.text);

  Future<void> _scanWithCamera() async {
    final scanned = await showDialog<String>(context: context, builder: (ctx) => Dialog(
      child: SizedBox(width: 420, height: 420, child: Stack(children: [
        MobileScanner(onDetect: (capture) {
          if (capture.barcodes.isEmpty) return;
          final value = capture.barcodes.first.rawValue;
          if (value != null && value.trim().isNotEmpty && Navigator.of(ctx).canPop()) {
            Navigator.of(ctx).pop(value.trim());
          }
        }),
        Positioned(top: 8,right: 8,child: IconButton.filled(onPressed:()=>Navigator.pop(ctx),icon:const Icon(Icons.close))),
        const Positioned(left:12,right:12,bottom:12,child:Text('Align the product barcode inside the camera view.',textAlign:TextAlign.center,style:TextStyle(color:Colors.white,backgroundColor:Colors.black54))),
      ])),
    ));
    if (scanned != null) await _scan(scanned);
    if (mounted) _barcodeFocus.requestFocus();
  }
  Future<void> _scan(String value) async {
    final code = value.trim();
    _typingStart = null;
    _barcode.clear();
    if(code.isEmpty) return;
    final rows = await _query('SELECT id,name,price,stock,gst_rate FROM products WHERE barcode=? OR code=? OR id IN (SELECT product_id FROM product_barcodes WHERE barcode=?) LIMIT 1',[drift.Variable(code),drift.Variable(code),drift.Variable(code)]);
    if(rows.isEmpty) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Barcode not found: $code'))); return; }
    final p=rows.first; final index=_cart.indexWhere((x)=>x['id']==p['id']);
    setState(() { if(index>=0){_cart[index]['qty']=(_cart[index]['qty'] as int)+1;} else {_cart.add({...p,'qty':1});} });
  }
  Future<void> _checkout() async {
    final paidController = TextEditingController(text: _cartTotalWithTax.toStringAsFixed(2));
    final customerName = TextEditingController();
    final customerMobile = TextEditingController();
    final customerAddress = TextEditingController();
    final customerGstin = TextEditingController();
    String paymentMethod = 'CASH';
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('Complete Sale'),
        content: SizedBox(width: 360, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: const Text('Invoice total'), trailing: Text('₹${_cartTotalWithTax.toStringAsFixed(2)}')),
          TextField(controller: customerName, decoration: const InputDecoration(labelText:'Customer name (optional)')),
          TextField(controller: customerMobile, keyboardType:TextInputType.phone, decoration: const InputDecoration(labelText:'Customer mobile (optional)')),
          TextField(controller: customerAddress, decoration: const InputDecoration(labelText:'Customer address (optional)')),
          TextField(controller: customerGstin, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText:'Customer GSTIN (optional)')),
          DropdownButtonFormField<String>(initialValue: paymentMethod, decoration: const InputDecoration(labelText: 'Payment method'), items: const [
            DropdownMenuItem(value:'CASH',child:Text('Cash')),
            DropdownMenuItem(value:'UPI',child:Text('UPI')),
            DropdownMenuItem(value:'CARD',child:Text('Card')),
            DropdownMenuItem(value:'BANK',child:Text('Bank Transfer')),
          ], onChanged: (v) => setDialogState(() => paymentMethod = v ?? 'CASH')),
          TextField(controller: paidController, keyboardType: const TextInputType.numberWithOptions(decimal:true), autofocus: true, onSubmitted: (_) => Navigator.pop(ctx, true), decoration: const InputDecoration(labelText:'Amount received')),
          const SizedBox(height:8), const Text('Enter 0 for full credit sale or a smaller amount for partial payment.',style:TextStyle(fontSize:12)),
        ]))),
        actions: [TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save Invoice'))],
      ),
    ));
    if (confirmed != true) { paidController.dispose(); customerName.dispose(); customerMobile.dispose(); customerAddress.dispose(); customerGstin.dispose(); return; }
    setState(()=>_busy=true);
    try {
      final paid = double.tryParse(paidController.text) ?? 0;
      if (paid < 0 || paid > _cartTotalWithTax + 0.01) throw ArgumentError('Received amount must be between zero and the invoice total.');
      final lines = _cart.map((p) => SaleLine(
        productId: p['id'] as int,
        name: p['name'] as String,
        quantity: (p['qty'] as num).toDouble(),
        unitPrice: (p['price'] as num).toDouble(),
        gstRate: (p['gst_rate'] as num?)?.toDouble() ?? 0,
      )).toList();
      final db = ref.read(appDatabaseProvider);
      int? customerId;
      if (customerName.text.trim().isNotEmpty || customerMobile.text.trim().isNotEmpty) {
        if (customerName.text.trim().isEmpty || customerMobile.text.trim().isEmpty) throw ArgumentError('Enter both customer name and mobile, or leave both blank.');
        final gstin = customerGstin.text.trim().toUpperCase();
        if (gstin.isNotEmpty && !RegExp(r'^\d{2}[A-Z]{5}\d{4}[A-Z][A-Z0-9]Z[A-Z0-9]$').hasMatch(gstin)) throw ArgumentError('Customer GSTIN must be a valid 15-character GSTIN.');
        final address = customerAddress.text.trim();
        final found = await db.customSelect('SELECT id FROM customers WHERE mobile=? LIMIT 1', variables:[drift.Variable(customerMobile.text.trim())]).getSingleOrNull();
        if (found != null) {
          customerId = found.data['id'] as int;
          if (address.isNotEmpty) await db.customStatement('UPDATE customers SET address=? WHERE id=?',[address,customerId]);
          if (gstin.isNotEmpty) await db.customStatement('UPDATE customers SET gstin=? WHERE id=?',[gstin,customerId]);
        } else {
          await db.customStatement('INSERT INTO customers(name,mobile,address,gstin) VALUES(?,?,?,?)',[customerName.text.trim(),customerMobile.text.trim(),address,gstin]);
          customerId = (await db.customSelect('SELECT last_insert_rowid() AS id').getSingle()).data['id'] as int;
        }
      }
      final result = await SalesRepository(db).createSale(
        lines: lines, customerId: customerId, payments: paid > 0 ? {paymentMethod: paid} : const {},
      );
      if (!mounted) return;
      setState(()=>_cart.clear());
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sale saved: ${result.invoiceNumber} • Total ₹${result.total.toStringAsFixed(2)} • Due ₹${result.balance.toStringAsFixed(2)}')));
      // Bill is printed automatically right after saving.
      try {
        await InvoicePrintService(db).printInvoice(result.invoiceId);
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sale saved, but print failed: $e')));
      }
      if (mounted) _barcodeFocus.requestFocus();
    } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Checkout failed: $e'))); }
    finally { paidController.dispose(); customerName.dispose(); customerMobile.dispose(); customerAddress.dispose(); customerGstin.dispose(); if(mounted) setState(()=>_busy=false); }
  }

  Widget _salesHistory() => FutureBuilder<List<Map<String,Object?>>>(
    future:_query('SELECT id,invoice_no,subtotal,tax,total,payment_method,status,created_at FROM invoices ORDER BY id DESC LIMIT 500'),
    builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return Center(child:Text('Sales history error: ${s.error}'));
      return ListView(children:[for(final r in s.data!) ListTile(
        leading:const Icon(Icons.receipt_long), title:Text('${r['invoice_no']} • ₹${r['total']}'),
        subtitle:Text('${r['created_at']} • ${r['payment_method']} • ${r['status']}'),
        trailing:Text('Tax ₹${r['tax']}'),
        onTap:()=>_showInvoice(r),
      )]);
    });

  Widget _collections()=>FutureBuilder<List<Map<String,Object?>>>(
    future:_query("SELECT i.id,i.invoice_no,i.total,i.status,i.created_at,c.name AS customer_name,COALESCE((SELECT SUM(p.amount) FROM payments p WHERE p.invoice_id=i.id),0) AS paid FROM invoices i LEFT JOIN customers c ON c.id=i.customer_id WHERE i.status IN ('DUE','PARTIAL') ORDER BY i.id DESC"),
    builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return Center(child:Text('Collection error: ${s.error}'));
      return ListView(children:[for(final r in s.data!)
        Builder(builder:(context){final balance=(r['total'] as num).toDouble()-(r['paid'] as num).toDouble();return ListTile(
          leading:const Icon(Icons.payments_outlined),title:Text('${r['invoice_no']} • ${r['customer_name']??'Walk-in'}'),
          subtitle:Text('Total ₹${r['total']} • Paid ₹${r['paid']} • Due ₹${balance.toStringAsFixed(2)}'),
          trailing:FilledButton(onPressed:()=>_collectDue(r,balance),child:const Text('Collect')),
        );}),
      ]);
    });

  Future<void> _collectDue(Map<String,Object?> invoice,double balance) async {
    final amount=TextEditingController(text:balance.toStringAsFixed(2));String method='CASH';
    final ok=await showDialog<bool>(context:context,builder:(c)=>StatefulBuilder(builder:(c,setDialog)=>AlertDialog(
      title:Text('Collect ${invoice['invoice_no']} due'),content:Column(mainAxisSize:MainAxisSize.min,children:[
        Text('Outstanding: ₹${balance.toStringAsFixed(2)}'),
        TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Amount received')),
        DropdownButtonFormField<String>(initialValue: method,decoration:const InputDecoration(labelText:'Payment method'),items:const [DropdownMenuItem(value:'CASH',child:Text('Cash')),DropdownMenuItem(value:'UPI',child:Text('UPI')),DropdownMenuItem(value:'CARD',child:Text('Card')),DropdownMenuItem(value:'BANK',child:Text('Bank Transfer'))],onChanged:(v)=>setDialog(()=>method=v??'CASH')),
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Save Payment'))],
    )));
    if(ok==true){try{
      final value=double.parse(amount.text);if(value<=0||value>balance+0.01)throw ArgumentError('Payment must be greater than zero and no more than the due amount.');
      final db=ref.read(appDatabaseProvider);final id=invoice['id'];
      await db.transaction(() async {
        await db.customStatement('INSERT INTO payments(invoice_id,method,amount) VALUES(?,?,?)',[id,method,value]);
        await db.customStatement('INSERT INTO payment_allocations(invoice_id,method,amount) VALUES(?,?,?)',[id,method,value]);
        final paid=(await db.customSelect('SELECT COALESCE(SUM(amount),0) AS paid FROM payments WHERE invoice_id=?',variables:[drift.Variable(id)]).getSingle()).data['paid'] as num;
        final status=paid.toDouble()+0.009 >= (invoice['total'] as num).toDouble()?'PAID':'PARTIAL';
        await db.customStatement('UPDATE invoices SET status=? WHERE id=?',[status,id]);
        await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',['Cash/Bank',value,0,'COLLECTION',id,'Due collection for ${invoice['invoice_no']}']);
        await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',['Customer Receivable',0,value,'COLLECTION',id,'Due collection for ${invoice['invoice_no']}']);
      });
      if(mounted){setState((){});ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Payment collected successfully.')));}
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Collection failed: $e')));}}
    amount.dispose();
  }

  Future<void> _showInvoice(Map<String,Object?> invoice) async {
    final items=await _query('SELECT product_name,qty,unit_price,tax_rate,line_total FROM invoice_items WHERE invoice_id=?',[drift.Variable<Object>(invoice['id'] as Object)]);
    if(!mounted)return;
    await showDialog<void>(context:context,builder:(c)=>AlertDialog(
      title:Text('Invoice ${invoice['invoice_no']}'),
      content:SizedBox(width:480,child:Column(mainAxisSize:MainAxisSize.min,children:[
        for(final item in items) ListTile(title:Text('${item['product_name']}'),subtitle:Text('${item['qty']} × ₹${item['unit_price']} • GST ${item['tax_rate']}%'),trailing:Text('₹${item['line_total']}')),
        const Divider(),ListTile(title:const Text('Subtotal'),trailing:Text('₹${invoice['subtotal']}')),
        ListTile(title:const Text('Tax'),trailing:Text('₹${invoice['tax']}')),
        ListTile(title:const Text('Grand Total'),trailing:Text('₹${invoice['total']}')),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Close')),FilledButton.icon(onPressed:() async { Navigator.pop(c); try { await InvoicePrintService(ref.read(appDatabaseProvider)).printInvoice(invoice['id'] as int); } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Print failed: $e'))); } },icon:const Icon(Icons.print),label:const Text('Print'))],
    ));
  }

  Widget _returns() => FutureBuilder<List<Map<String,Object?>>>(
    future:_query('SELECT r.id,r.return_no,r.amount,r.reason,r.created_at,i.invoice_no FROM invoice_returns r JOIN invoices i ON i.id=r.invoice_id ORDER BY r.id DESC'),
    builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return Center(child:Text('Returns error: ${s.error}'));
      return Column(children:[
        Align(alignment:Alignment.centerRight,child:FilledButton.icon(onPressed:_createReturn,icon:const Icon(Icons.assignment_return),label:const Text('Create Return'))),
        Expanded(child:s.data!.isEmpty?const Center(child:Text('No sales returns')):ListView(children:[for(final r in s.data!)ListTile(
          leading:const Icon(Icons.assignment_return),title:Text('${r['return_no']} • ${r['invoice_no']}'),
          subtitle:Text('${r['reason']} • ${r['created_at']}'),trailing:Text('₹${r['amount']}'),
        )])),
      ]);
    });

  Future<void> _createReturn() async {
    final invoice=TextEditingController();final code=TextEditingController();final qty=TextEditingController(text:'1');final reason=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      title:const Text('Sales Return'),content:SizedBox(width:440,child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:invoice,decoration:const InputDecoration(labelText:'Original invoice number')),
        TextField(controller:code,decoration:const InputDecoration(labelText:'Product barcode / code')),
        TextField(controller:qty,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Return quantity')),
        TextField(controller:reason,decoration:const InputDecoration(labelText:'Return reason')),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Process Return'))],
    ));
    if(ok==true){
      try{
        final db=ref.read(appDatabaseProvider);final q=double.parse(qty.text);
        if(q<=0||reason.text.trim().isEmpty)throw ArgumentError('Enter a valid quantity and reason.');
        await db.transaction(() async {
          // Use bound variables for all user-entered values.
          final invoiceRows=await db.customSelect('SELECT id FROM invoices WHERE invoice_no=?',variables:[drift.Variable(invoice.text.trim())]).get();
          if(invoiceRows.isEmpty)throw StateError('Invoice not found.');
          final invoiceId=invoiceRows.first.data['id'];
          final productRows=await db.customSelect('SELECT id,name,price,gst_rate FROM products WHERE barcode=? OR code=? OR id IN (SELECT product_id FROM product_barcodes WHERE barcode=?)',variables:[drift.Variable(code.text.trim()),drift.Variable(code.text.trim()),drift.Variable(code.text.trim())]).get();
          if(productRows.isEmpty)throw StateError('Product not found.');
          final product=productRows.first.data;final sold=await db.customSelect('SELECT COALESCE(SUM(qty),0) AS qty, MAX(unit_price) AS unit_price, MAX(tax_rate) AS tax_rate, MAX(cost_price) AS cost_price FROM invoice_items WHERE invoice_id=? AND product_id=?',variables:[drift.Variable(invoiceId),drift.Variable(product['id'])]).getSingle();
          final already=await db.customSelect('SELECT COALESCE(SUM(ri.qty),0) AS qty FROM invoice_return_items ri JOIN invoice_returns rr ON rr.id=ri.return_id WHERE rr.invoice_id=? AND ri.product_id=?',variables:[drift.Variable(invoiceId),drift.Variable(product['id'])]).getSingle();
          final available=(sold.data['qty'] as num).toDouble()-(already.data['qty'] as num).toDouble();
          if(q>available)throw StateError('Return quantity exceeds unreturned sold quantity ($available).');
          final price=(sold.data['unit_price'] as num).toDouble();final tax=(sold.data['tax_rate'] as num).toDouble();final amount=q*price*(1+tax/100);
          final retNo='RET-${DateTime.now().year}-${DateTime.now().microsecondsSinceEpoch}';
          await db.customStatement('INSERT INTO invoice_returns(invoice_id,return_no,amount,reason) VALUES(?,?,?,?)',[invoiceId,retNo,amount,reason.text.trim()]);
          final returnId=(await db.customSelect('SELECT last_insert_rowid() AS id').getSingle()).data['id'];
          await db.customStatement('INSERT INTO invoice_return_items(return_id,product_id,qty,amount) VALUES(?,?,?,?)',[returnId,product['id'],q,amount]);
          await db.customStatement('UPDATE products SET stock=stock+? WHERE id=?',[q,product['id']]);
          await db.customStatement('INSERT INTO stock_movements(product_id,movement_type,quantity,reference) VALUES(?,?,?,?)',[product['id'],'SALES_RETURN',q,retNo]);
          await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',['Sales Returns',amount,0,'SALES_RETURN',returnId,'Return against ${invoice.text.trim()}']);
          await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',['Customer Refund Payable',0,amount,'SALES_RETURN',returnId,'Refund due for ${invoice.text.trim()}']);
          final returnedCost=q*(sold.data['cost_price'] as num).toDouble();
          if(returnedCost>0){await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',['Inventory',returnedCost,0,'SALES_RETURN',returnId,'Returned stock cost']);await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',['Cost of Goods Sold',0,returnedCost,'SALES_RETURN',returnId,'Reverse cost for returned stock']);}
        });
        if(mounted){setState((){});ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Return processed and stock restored.')));}
      }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Return failed: $e')));}
    }
    invoice.dispose();code.dispose();qty.dispose();reason.dispose();
  }

  Widget _purchases() => FutureBuilder<List<Map<String,Object?>>>(
    future:_query('SELECT id,supplier_name,invoice_no,total,status,created_at FROM purchases ORDER BY id DESC'),
    builder:(c,s){
      if(s.connectionState != ConnectionState.done) return const Center(child:CircularProgressIndicator());
      if(s.hasError) return Center(child:Text('Purchase error: ${s.error}'));
      return Column(children:[
        Align(alignment:Alignment.centerRight,child:FilledButton.icon(onPressed:_newPurchase,icon:const Icon(Icons.add),label:const Text('New Purchase'))),
        Expanded(child:s.data!.isEmpty ? const Center(child:Text('No purchases yet')) : ListView(children:[for(final r in s.data!) ListTile(
          leading:const Icon(Icons.shopping_bag_outlined), title:Text('${r['supplier_name']}'),
          subtitle:Text('Invoice: ${r['invoice_no'] ?? '-'} • ${r['status']} • ${r['created_at']}'),
          trailing:Text('₹${r['total']}'),
        )])),
      ]);
    });

  Future<void> _newPurchase() async {
    final supplier=TextEditingController();
    final invoice=TextEditingController();
    final barcode=TextEditingController();
    final qty=TextEditingController(text:'1');
    final cost=TextEditingController(text:'0');
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      title:const Text('Receive Purchase Stock'),
      content:SizedBox(width:440,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:supplier,decoration:const InputDecoration(labelText:'Supplier name')),
        TextField(controller:invoice,decoration:const InputDecoration(labelText:'Supplier invoice number')),
        TextField(controller:barcode,decoration:const InputDecoration(labelText:'Product barcode / code')),
        TextField(controller:qty,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Received quantity')),
        TextField(controller:cost,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Purchase cost per unit')),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Receive Stock'))],
    ));
    if(ok==true){
      try {
        final code=barcode.text.trim();
        final products=await _query('SELECT id,name FROM products WHERE barcode=? OR code=? LIMIT 1',[drift.Variable(code),drift.Variable(code)]);
        if(products.isEmpty) throw StateError('Product barcode/code not found. Create the product first.');
        final q=double.tryParse(qty.text)??0; final c=double.tryParse(cost.text)??0;
        if(supplier.text.trim().isEmpty || q<=0 || c<0) throw ArgumentError('Enter supplier, valid quantity and cost.');
        final db=ref.read(appDatabaseProvider); final product=products.first; final total=q*c;
        await db.transaction(() async {
          var supplierRow=await db.customSelect('SELECT id FROM suppliers WHERE name=? LIMIT 1',variables:[drift.Variable(supplier.text.trim())]).getSingleOrNull();
          int supplierId;
          if(supplierRow==null){await db.customStatement('INSERT INTO suppliers(name) VALUES(?)',[supplier.text.trim()]);supplierId=(await db.customSelect('SELECT last_insert_rowid() AS id').getSingle()).data['id'] as int;}else{supplierId=supplierRow.data['id'] as int;}
          await db.customStatement('INSERT INTO purchases(supplier_name,invoice_no,total,status,supplier_id) VALUES(?,?,?,?,?)',[supplier.text.trim(),invoice.text.trim(),total,'RECEIVED',supplierId]);
          final purchaseId=(await db.customSelect('SELECT last_insert_rowid() AS id').getSingle()).data['id'];
          await db.customStatement('INSERT INTO purchase_items(purchase_id,product_id,product_name,qty,unit_cost,line_total) VALUES(?,?,?,?,?,?)',[purchaseId,product['id'],product['name'],q,c,total]);
          await db.customStatement('UPDATE products SET stock=stock+?,cost=? WHERE id=?',[q,c,product['id']]);
          await db.customStatement('INSERT INTO stock_movements(product_id,movement_type,quantity,reference) VALUES(?,?,?,?)',[product['id'],'PURCHASE',q,'PURCHASE-$purchaseId']);
          await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',['Inventory',total,0,'PURCHASE',purchaseId,'Stock received from ${supplier.text.trim()}']);
          await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',['Supplier Payable',0,total,'PURCHASE',purchaseId,'Supplier payable ${supplier.text.trim()}']);
        });
        if(mounted){setState((){});ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Purchase received and stock updated.')));}
      } catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Purchase failed: $e')));}
    }
    supplier.dispose();invoice.dispose();barcode.dispose();qty.dispose();cost.dispose();
  }

  Widget _purchaseReturns()=>FutureBuilder<List<Map<String,Object?>>>(
    future:_query('SELECT pr.id,pr.return_no,pr.amount,pr.reason,pr.created_at,p.invoice_no FROM purchase_returns pr JOIN purchases p ON p.id=pr.purchase_id ORDER BY pr.id DESC'),
    builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return Center(child:Text('Purchase return error: ${s.error}'));
      return Column(children:[
        Align(alignment:Alignment.centerRight,child:FilledButton.icon(onPressed:_createPurchaseReturn,icon:const Icon(Icons.assignment_return),label:const Text('New Purchase Return'))),
        Expanded(child:s.data!.isEmpty?const Center(child:Text('No purchase returns')):ListView(children:[for(final r in s.data!)ListTile(
          title:Text('${r['return_no']} • ${r['invoice_no']??'No supplier invoice'}'),subtitle:Text('${r['reason']} • ${r['created_at']}'),trailing:Text('₹${r['amount']}'),
        )])),
      ]);
    });

  Future<void> _createPurchaseReturn() async {
    final purchase=TextEditingController();final code=TextEditingController();final qty=TextEditingController(text:'1');final reason=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      title:const Text('Purchase Return'),content:SizedBox(width:440,child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:purchase,decoration:const InputDecoration(labelText:'Purchase ID (from purchase history)')),
        TextField(controller:code,decoration:const InputDecoration(labelText:'Product barcode / code')),
        TextField(controller:qty,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Return quantity')),
        TextField(controller:reason,decoration:const InputDecoration(labelText:'Return reason')),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Process Return'))],
    ));
    if(ok==true){try{
      final purchaseId=int.parse(purchase.text);final q=double.parse(qty.text);if(q<=0||reason.text.trim().isEmpty)throw ArgumentError('Enter valid quantity and reason.');
      final db=ref.read(appDatabaseProvider);
      await db.transaction(() async {
        final purchaseRow=await db.customSelect('SELECT id FROM purchases WHERE id=?',variables:[drift.Variable(purchaseId)]).getSingleOrNull();
        if(purchaseRow==null)throw StateError('Purchase ID not found.');
        final productRows=await db.customSelect('SELECT id,name,cost FROM products WHERE barcode=? OR code=? OR id IN (SELECT product_id FROM product_barcodes WHERE barcode=?)',variables:[drift.Variable(code.text.trim()),drift.Variable(code.text.trim()),drift.Variable(code.text.trim())]).get();
        if(productRows.isEmpty)throw StateError('Product not found.');final product=productRows.first.data;
        final purchased=await db.customSelect('SELECT COALESCE(SUM(qty),0) AS qty,MAX(unit_cost) AS unit_cost FROM purchase_items WHERE purchase_id=? AND product_id=?',variables:[drift.Variable(purchaseId),drift.Variable(product['id'])]).getSingle();
        final returned=await db.customSelect('SELECT COALESCE(SUM(ri.qty),0) AS qty FROM purchase_return_items ri JOIN purchase_returns rr ON rr.id=ri.return_id WHERE rr.purchase_id=? AND ri.product_id=?',variables:[drift.Variable(purchaseId),drift.Variable(product['id'])]).getSingle();
        final remaining=(purchased.data['qty'] as num).toDouble()-(returned.data['qty'] as num).toDouble();if(q>remaining)throw StateError('Return quantity exceeds purchased balance ($remaining).');
        final cost=(purchased.data['unit_cost'] as num).toDouble();final amount=q*cost;final retNo='PRET-${DateTime.now().microsecondsSinceEpoch}';
        await db.customStatement('INSERT INTO purchase_returns(purchase_id,return_no,amount,reason) VALUES(?,?,?,?)',[purchaseId,retNo,amount,reason.text.trim()]);
        final returnId=(await db.customSelect('SELECT last_insert_rowid() AS id').getSingle()).data['id'];
        await db.customStatement('INSERT INTO purchase_return_items(return_id,product_id,qty,amount) VALUES(?,?,?,?)',[returnId,product['id'],q,amount]);
        final current=(await db.customSelect('SELECT stock FROM products WHERE id=?',variables:[drift.Variable(product['id'])]).getSingle()).data['stock'] as num;
        if(current.toDouble()<q)throw StateError('Current stock is less than the return quantity.');
        await db.customStatement('UPDATE products SET stock=stock-? WHERE id=?',[q,product['id']]);
        await db.customStatement('INSERT INTO stock_movements(product_id,movement_type,quantity,reference) VALUES(?,?,?,?)',[product['id'],'PURCHASE_RETURN',-q,retNo]);
        await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',['Supplier Payable',amount,0,'PURCHASE_RETURN',returnId,'Purchase return $retNo']);
        await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',['Inventory',0,amount,'PURCHASE_RETURN',returnId,'Returned inventory $retNo']);
      });
      if(mounted){setState((){});ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Purchase return recorded and stock reduced.')));}
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Purchase return failed: $e')));}}
    purchase.dispose();code.dispose();qty.dispose();reason.dispose();
  }

  Widget _supplierPayments()=>FutureBuilder<List<Map<String,Object?>>>(
    future:_query('SELECT sp.id,sp.method,sp.amount,sp.note,sp.created_at,s.name AS supplier_name FROM supplier_payments sp LEFT JOIN suppliers s ON s.id=sp.supplier_id ORDER BY sp.id DESC'),
    builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return Center(child:Text('Supplier payment error: ${s.error}'));
      return Column(children:[
        Align(alignment:Alignment.centerRight,child:FilledButton.icon(onPressed:_recordSupplierPayment,icon:const Icon(Icons.payments),label:const Text('Record Payment'))),
        Expanded(child:s.data!.isEmpty?const Center(child:Text('No supplier payments')):ListView(children:[for(final r in s.data!)ListTile(
          leading:const Icon(Icons.local_shipping_outlined),title:Text('${r['supplier_name']??'Supplier'} • ₹${r['amount']}'),subtitle:Text('${r['method']} • ${r['note']??''} • ${r['created_at']}'),
        )])),
      ]);
    });

  Future<void> _recordSupplierPayment() async {
    final name=TextEditingController();final amount=TextEditingController();final note=TextEditingController();String method='CASH';
    final ok=await showDialog<bool>(context:context,builder:(c)=>StatefulBuilder(builder:(c,setDialog)=>AlertDialog(
      title:const Text('Supplier Payment'),content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,decoration:const InputDecoration(labelText:'Supplier name')),
        TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Amount paid')),
        DropdownButtonFormField<String>(initialValue: method,decoration:const InputDecoration(labelText:'Payment method'),items:const [DropdownMenuItem(value:'CASH',child:Text('Cash')),DropdownMenuItem(value:'UPI',child:Text('UPI')),DropdownMenuItem(value:'BANK',child:Text('Bank'))],onChanged:(v)=>setDialog(()=>method=v??'CASH')),
        TextField(controller:note,decoration:const InputDecoration(labelText:'Note / reference')),
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Save Payment'))],
    )));
    if(ok==true){try{
      final value=double.parse(amount.text);if(name.text.trim().isEmpty||value<=0)throw ArgumentError('Enter supplier name and a positive amount.');
      final db=ref.read(appDatabaseProvider);
      await db.transaction(() async {
        var supplier=await db.customSelect('SELECT id FROM suppliers WHERE name=? LIMIT 1',variables:[drift.Variable(name.text.trim())]).getSingleOrNull();
        int supplierId;
        if(supplier==null){await db.customStatement('INSERT INTO suppliers(name) VALUES(?)',[name.text.trim()]);supplierId=(await db.customSelect('SELECT last_insert_rowid() AS id').getSingle()).data['id'] as int;}else{supplierId=supplier.data['id'] as int;}
        await db.customStatement('INSERT INTO supplier_payments(supplier_id,method,amount,note) VALUES(?,?,?,?)',[supplierId,method,value,note.text.trim()]);
        final paymentId=(await db.customSelect('SELECT last_insert_rowid() AS id').getSingle()).data['id'];
        await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',['Supplier Payable',value,0,'SUPPLIER_PAYMENT',paymentId,'Payment to ${name.text.trim()}']);
        await db.customStatement('INSERT INTO ledger_entries(account_name,debit,credit,reference_type,reference_id,narration) VALUES(?,?,?,?,?,?)',['Cash/Bank',0,value,'SUPPLIER_PAYMENT',paymentId,'Supplier payment by $method']);
      });
      if(mounted){setState((){});ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Supplier payment recorded.')));}
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Supplier payment failed: $e')));}}
    name.dispose();amount.dispose();note.dispose();
  }

  Widget _inventory()=>FutureBuilder<List<Map<String,Object?>>>(future:_query('SELECT id,name,barcode,stock,unit,min_stock FROM products ORDER BY name'),builder:(c,s){
    if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
    if(s.hasError)return Center(child:Text('${s.error}'));
    return ListView(children:[for(final r in s.data!)ListTile(
      leading:Icon(Icons.inventory, color:((r['stock'] as num).toDouble() <= (r['min_stock'] as num).toDouble())?Colors.orange:null),
      title:Text('${r['name']}'),subtitle:Text('${r['barcode']??'No barcode'} • Reorder at ${r['min_stock']} ${r['unit']}'),
      trailing:Row(mainAxisSize:MainAxisSize.min,children:[Text('${r['stock']} ${r['unit']}'),IconButton(tooltip:'Adjust stock',icon:const Icon(Icons.tune),onPressed:()=>_adjustStock(r))]),
    )]);
  });

  Future<void> _adjustStock(Map<String,Object?> product) async {
    final qty=TextEditingController(); final reason=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      title:Text('Adjust ${product['name']} stock'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        Text('Current stock: ${product['stock']} ${product['unit']}'),
        TextField(controller:qty,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration:const InputDecoration(labelText:'Change quantity (+/-)')),
        TextField(controller:reason,decoration:const InputDecoration(labelText:'Reason')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Save'))],
    ));
    if(ok==true){try{await InventoryRepository(ref.read(appDatabaseProvider)).adjustStock(productId:product['id'] as int,quantityChange:double.parse(qty.text),reason:reason.text);if(mounted)setState((){});}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Adjustment failed: $e')));}}
    qty.dispose();reason.dispose();
  }
  Widget _accounts()=>FutureBuilder<List<Map<String,Object?>>>(
    future:_query('SELECT method,COALESCE(SUM(amount),0) AS total FROM payments GROUP BY method'),
    builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return Center(child:Text('Accounts error: ${s.error}'));
      return ListView(children:[
        const Text('Payment collection summary',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
        for(final r in s.data!)ListTile(title:Text('${r['method']}'),trailing:Text('₹${r['total']}')),
        const Divider(),
        FutureBuilder<List<Map<String,Object?>>>(future:_query('SELECT COALESCE(SUM(amount),0) AS total FROM expenses'),builder:(c,e)=>ListTile(title:const Text('Total expenses'),trailing:Text('₹${e.data?.first['total']??0}'))),
        FutureBuilder<List<Map<String,Object?>>>(future:_query("SELECT COALESCE(SUM(i.total-COALESCE((SELECT SUM(p.amount) FROM payments p WHERE p.invoice_id=i.id),0)),0) AS due FROM invoices i WHERE i.status IN ('DUE','PARTIAL')"),builder:(c,e)=>ListTile(title:const Text('Customer outstanding'),trailing:Text('₹${e.data?.first['due']??0}'))),
        FutureBuilder<List<Map<String,Object?>>>(future:_query("SELECT COALESCE(SUM(credit-debit),0) AS balance FROM ledger_entries WHERE account_name='Sales Revenue'"),builder:(c,e)=>ListTile(title:const Text('Sales ledger credit'),trailing:Text('₹${e.data?.first['balance']??0}'))),
      ]);
    });

  Widget _reports()=>FutureBuilder<List<Map<String,Object?>>>(
    future:_query("""SELECT (SELECT COUNT(*) FROM invoices) AS bills, (SELECT COALESCE(SUM(total),0) FROM invoices) AS sales, (SELECT COALESCE(SUM(total),0) FROM invoices)-(SELECT COALESCE(SUM(amount),0) FROM payments) AS due, (SELECT COALESCE(SUM(tax),0) FROM invoices) AS gst, (SELECT COALESCE(SUM(amount),0) FROM expenses) AS expenses, (SELECT COUNT(*) FROM products) AS products, (SELECT COUNT(*) FROM products WHERE stock<=min_stock) AS low_stock, (SELECT COALESCE(SUM(stock*cost),0) FROM products) AS inventory_value, (SELECT COALESCE(SUM(credit-debit),0) FROM ledger_entries WHERE account_name='Sales Revenue') AS revenue, (SELECT COALESCE(SUM(debit-credit),0) FROM ledger_entries WHERE account_name='Sales Returns') AS returns, (SELECT COALESCE(SUM(debit-credit),0) FROM ledger_entries WHERE account_name='Cost of Goods Sold') AS cogs, (SELECT COALESCE(SUM(debit-credit),0) FROM ledger_entries WHERE account_name='Expense') AS expense_ledger, (SELECT COALESCE(SUM(credit-debit),0) FROM ledger_entries WHERE account_name='Supplier Payable') AS payables, (SELECT COALESCE(SUM(debit-credit),0) FROM ledger_entries WHERE account_name='Customer Receivable') AS receivables"""),
    builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return Center(child:Text('Reports error: ${s.error}'));
      final r=s.data!.first;
      return GridView.count(crossAxisCount:MediaQuery.sizeOf(context).width>900?4:MediaQuery.sizeOf(context).width>600?2:1,childAspectRatio:2.2,children:[
        _metric('Total Bills','${r['bills']}'),
        _metric('Total Sales','₹${(r['sales'] as num).toStringAsFixed(2)}'),
        _metric('Outstanding','₹${(r['due'] as num).toStringAsFixed(2)}'),
        _metric('GST Collected','₹${(r['gst'] as num).toStringAsFixed(2)}'),
        _metric('Expenses','₹${(r['expenses'] as num).toStringAsFixed(2)}'),
        _metric('Products','${r['products']}'),
        _metric('Low Stock','${r['low_stock']}'),
        _metric('Inventory Value','₹${(r['inventory_value'] as num).toStringAsFixed(2)}'),
        _metric('Receivables','₹${(r['receivables'] as num).toStringAsFixed(2)}'),
        _metric('Supplier Payables','₹${(r['payables'] as num).toStringAsFixed(2)}'),
        _metric('Operating Profit (Basic)','₹${((r['revenue'] as num)-(r['returns'] as num)-(r['cogs'] as num)-(r['expense_ledger'] as num)).toStringAsFixed(2)}'),
      ]);
    });

  Widget _metric(String title,String value)=>Card(child:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Text(title),const SizedBox(height:8),Text(value,style:Theme.of(context).textTheme.headlineMedium)])));
  Widget _staff()=>FutureBuilder<List<Map<String,Object?>>>(
    future:_query('SELECT u.id,u.username,u.full_name,u.is_active,u.last_login_at,r.name AS role_name FROM users u JOIN roles r ON r.id=u.role_id ORDER BY u.id'),
    builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return Center(child:Text('Staff error: ${s.error}'));
      return Column(children:[
        Align(alignment:Alignment.centerRight,child:Wrap(spacing:10,runSpacing:8,children:[OutlinedButton.icon(onPressed:_changeOwnPassword,icon:const Icon(Icons.lock_reset),label:const Text('Change My Password')),FilledButton.icon(onPressed:_addStaff,icon:const Icon(Icons.person_add),label:const Text('Add Staff User'))])),
        Expanded(child:ListView(children:[for(final r in s.data!)ListTile(
          leading:Icon(Icons.badge,color:r['is_active']==1?Colors.green:Colors.grey),
          title:Text('${r['full_name']} (${r['username']})'),
          subtitle:Text('${r['role_name']} • Last login: ${r['last_login_at']??'Never'}'),
          trailing:Row(mainAxisSize:MainAxisSize.min,children:[IconButton(icon:const Icon(Icons.edit),tooltip:'Edit user / reset password',onPressed:()=>_editStaff(r)),Switch(value:r['is_active']==1,onChanged:(v)=>_toggleStaff(r['id'] as int,v))]),
        )])),
      ]);
    });

  Future<void> _addStaff() async {
    final name=TextEditingController();final username=TextEditingController();final password=TextEditingController();
    String role='Cashier';
    final ok=await showDialog<bool>(context:context,builder:(c)=>StatefulBuilder(builder:(c,setDialog)=>AlertDialog(
      title:const Text('Create Staff Login'),content:SizedBox(width:420,child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,decoration:const InputDecoration(labelText:'Full name')),
        TextField(controller:username,decoration:const InputDecoration(labelText:'Username (3–40 characters)')),
        TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'Temporary password (minimum 6 characters)')),
        DropdownButtonFormField<String>(initialValue:role,decoration:const InputDecoration(labelText:'Role'),items:const [DropdownMenuItem(value:'Manager',child:Text('Manager')),DropdownMenuItem(value:'Cashier',child:Text('Cashier')),DropdownMenuItem(value:'Staff',child:Text('Staff'))],onChanged:(v)=>setDialog(()=>role=v??'Cashier')),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Create User'))],
    )));
    if(ok==true){try{
      final uname=username.text.trim().toLowerCase();
      if(name.text.trim().isEmpty||!RegExp(r'^[a-z0-9._-]{3,40}$').hasMatch(uname)||password.text.length<6)throw ArgumentError('Check name, username and password requirements.');
      final db=ref.read(appDatabaseProvider);
      final roleRow=await db.customSelect('SELECT id FROM roles WHERE name=?',variables:[drift.Variable(role)]).getSingle();
      final hash=ref.read(passwordHasherProvider).hash(password.text);
      await db.customStatement('INSERT INTO users(username,full_name,password_hash,role_id) VALUES(?,?,?,?)',[uname,name.text.trim(),hash,roleRow.data['id']]);
      if(mounted){setState((){});ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Staff account created. Share the temporary password securely.')));}
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('User creation failed: $e')));}}
    name.dispose();username.dispose();password.dispose();
  }

  Future<void> _editStaff(Map<String,Object?> user) async {
    final actor=ref.read(authControllerProvider).user;
    if(actor==null||!actor.can(Perm.usersManage)){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('You do not have permission to edit users.')));return;}
    final db=ref.read(appDatabaseProvider);
    final roleRows=await _query('SELECT id,name FROM roles ORDER BY id');
    final current=await db.customSelect('SELECT role_id FROM users WHERE id=?',variables:[drift.Variable<Object>(user['id'] as Object)]).getSingle();
    int roleId=current.data['role_id'] as int;
    final name=TextEditingController(text:'${user['full_name']}');
    final password=TextEditingController();
    final isSelf=actor.id==user['id'];
    if(!mounted){name.dispose();password.dispose();return;}
    final ok=await showDialog<bool>(context:context,builder:(c)=>StatefulBuilder(builder:(c,setDialog)=>AlertDialog(
      title:Text('Edit ${user['username']}'),content:SizedBox(width:420,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,decoration:const InputDecoration(labelText:'Full name')),
        const SizedBox(height:8),
        DropdownButtonFormField<int>(initialValue:roleId,decoration:InputDecoration(labelText:'Role',helperText:isSelf?'You cannot change your own role.':null),items:[for(final r in roleRows)DropdownMenuItem(value:r['id'] as int,child:Text('${r['name']}'))],onChanged:isSelf?null:(v)=>setDialog(()=>roleId=v??roleId)),
        const SizedBox(height:8),
        TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'New password (leave blank to keep current)',helperText:'Minimum 6 characters')),
      ]))),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Save'))],
    )));
    if(ok==true){try{
      if(name.text.trim().isEmpty)throw ArgumentError('Full name is required.');
      if(password.text.isNotEmpty&&password.text.length<6)throw ArgumentError('Password must be at least 6 characters.');
      await db.customStatement('UPDATE users SET full_name=?,role_id=? WHERE id=?',[name.text.trim(),roleId,user['id']]);
      if(password.text.isNotEmpty){
        final hash=ref.read(passwordHasherProvider).hash(password.text);
        await db.customStatement('UPDATE users SET password_hash=? WHERE id=?',[hash,user['id']]);
      }
      await ref.read(auditServiceProvider).log('user.updated',userId:actor.id,username:actor.username,entity:'users',entityId:'${user['id']}',details:password.text.isNotEmpty?'profile and password reset':'profile updated');
      if(mounted){setState((){});ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(password.text.isNotEmpty?'User updated and password changed.':'User updated.')));}
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Update failed: $e')));}}
    name.dispose();password.dispose();
  }

  Future<void> _changeOwnPassword() async {
    final actor=ref.read(authControllerProvider).user;
    if(actor==null)return;
    final oldPw=TextEditingController();final newPw=TextEditingController();final confirm=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      title:const Text('Change My Password'),content:SizedBox(width:380,child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:oldPw,obscureText:true,decoration:const InputDecoration(labelText:'Current password')),
        TextField(controller:newPw,obscureText:true,decoration:const InputDecoration(labelText:'New password (minimum 6 characters)')),
        TextField(controller:confirm,obscureText:true,decoration:const InputDecoration(labelText:'Confirm new password')),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Change'))],
    ));
    if(ok==true){try{
      final db=ref.read(appDatabaseProvider);
      final hasher=ref.read(passwordHasherProvider);
      final row=await db.customSelect('SELECT password_hash FROM users WHERE id=?',variables:[drift.Variable.withInt(actor.id)]).getSingle();
      if(!hasher.verify(oldPw.text,row.data['password_hash'] as String))throw ArgumentError('Current password is wrong.');
      if(newPw.text.length<6)throw ArgumentError('New password must be at least 6 characters.');
      if(newPw.text!=confirm.text)throw ArgumentError('New passwords do not match.');
      await db.customStatement('UPDATE users SET password_hash=? WHERE id=?',[hasher.hash(newPw.text),actor.id]);
      await ref.read(auditServiceProvider).log('user.password_changed',userId:actor.id,username:actor.username,entity:'users',entityId:'${actor.id}');
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Password changed.')));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Password change failed: $e')));}}
    oldPw.dispose();newPw.dispose();confirm.dispose();
  }

  Future<void> _toggleStaff(int id,bool active) async {
    final self=ref.read(authControllerProvider).user;
    if(!active&&self!=null&&self.id==id){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('You cannot deactivate your own account.')));return;}
    try{await ref.read(appDatabaseProvider).customStatement('UPDATE users SET is_active=? WHERE id=?',[active?1:0,id]);if(mounted)setState((){});}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}
  }
  Widget _backup()=>Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),child:Card(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
    const Icon(Icons.backup_outlined,size:48),const SizedBox(height:12),
    const Text('Local Database Backup',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
    const SizedBox(height:8),const Text('Create a timestamped copy of your offline business database. Keep another copy on a USB drive for protection.'),
    const SizedBox(height:16),FilledButton.icon(onPressed:_createBackup,icon:const Icon(Icons.save_alt),label:const Text('Create Backup Now')),
    const SizedBox(height:8),OutlinedButton.icon(onPressed:_restoreBackup,icon:const Icon(Icons.restore),label:const Text('Restore from Backup')),
    const SizedBox(height:8),const Text('Restore replaces all current business records with the selected backup. Make a fresh backup first.',textAlign:TextAlign.center,style:TextStyle(fontSize:12)),
  ])))));

  Future<void> _restoreBackup() async {
    final confirmed=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      title:const Text('Restore database?'),
      content:const Text('This replaces all current products, customers, invoices, payments, stock and settings with the selected backup. Create a backup of current data first. Continue?'),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Continue'))],
    ));
    if(confirmed!=true)return;
    try{
      final path=await restoreLocalBackup(ref.read(appDatabaseProvider));
      if(path==null)return;
      await ref.read(authControllerProvider.notifier).retry();
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Database restored from $path. Please sign in again.')));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Restore failed: $e')));}
  }

  Future<void> _createBackup() async {
    try {
      final path=await createLocalBackup(ref.read(appDatabaseProvider));
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Backup created: $path')));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Backup failed: $e')));}
  }

}
