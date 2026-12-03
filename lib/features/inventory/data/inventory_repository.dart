import 'package:drift/drift.dart';
import '../../../core/database/app_database.dart';

class InventoryRepository {
  InventoryRepository(this.db);
  final AppDatabase db;

  Future<void> adjustStock({required int productId,
    required double quantityChange, required String reason,
    String? reference}) async {
    if (quantityChange == 0) throw ArgumentError('Adjustment quantity cannot be zero.');
    if (reason.trim().isEmpty) throw ArgumentError('Adjustment reason is required.');
    await db.transaction(() async {
      final product = await db.customSelect(
        'SELECT stock FROM products WHERE id=?',
        variables: [Variable.withInt(productId)],
      ).getSingleOrNull();
      if (product == null) throw StateError('Product not found.');
      final before = (product.data['stock'] as num).toDouble();
      final after = before + quantityChange;
      if (after < 0) throw StateError('Stock cannot become negative.');
      await db.customStatement('UPDATE products SET stock=? WHERE id=?', [after, productId]);
      await db.customStatement('INSERT INTO stock_adjustments(product_id,quantity_before,quantity_change,quantity_after,reason,reference) VALUES(?,?,?,?,?,?)',
        [productId, before, quantityChange, after, reason.trim(), reference]);
      await db.customStatement('INSERT INTO stock_movements(product_id,movement_type,quantity,reference) VALUES(?,?,?,?)',
        [productId, 'ADJUSTMENT', quantityChange, reference ?? reason.trim()]);
    });
  }
}
