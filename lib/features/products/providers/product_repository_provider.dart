import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../stock/providers/stock_repository_provider.dart';
import '../repositories/local_product_repository.dart';
import '../repositories/product_repository.dart';

/// Provider instance [ProductRepository].
///
/// Terhubung otomatis ke [stockRepositoryProvider] sehingga aturan integritas
/// tolak hapus bahan terpakai resep & kalkulasi ulang HPP otomatis langsung aktif.
final productRepositoryProvider = Provider<ProductRepository>((ref) {
  final stockRepository = ref.watch(stockRepositoryProvider);
  return LocalProductRepository(stockRepository: stockRepository);
});
