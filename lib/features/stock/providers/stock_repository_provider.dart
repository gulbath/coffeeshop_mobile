import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/local_stock_repository.dart';
import '../repositories/stock_repository.dart';

/// Provider instance [StockRepository].
///
/// Default memakai [LocalStockRepository] (in-memory + seed data LIMA Coffee)
/// dan dapat di-override ke implementasi SQLite/Firebase/REST API tanpa mengubah UI.
final stockRepositoryProvider = Provider<StockRepository>((ref) {
  return LocalStockRepository();
});
