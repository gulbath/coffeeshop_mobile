import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../stock/models/ingredient_model.dart';
import '../../stock/providers/stock_providers.dart';
import '../repositories/product_repository.dart';
import 'product_repository_provider.dart';

/// Input item pesanan dari modul POS (Anggota 3) untuk pemotongan stok bahan baku.
@immutable
class OrderItemInput {
  const OrderItemInput({
    required this.productId,
    required this.quantity,
  });

  final String productId;

  /// Jumlah porsi/cup produk yang dibeli dalam transaksi POS.
  final int quantity;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is OrderItemInput &&
        other.productId == productId &&
        other.quantity == quantity;
  }

  @override
  int get hashCode => Object.hash(productId, quantity);

  @override
  String toString() =>
      'OrderItemInput(productId: $productId, quantity: $quantity)';
}

/// Ringkasan hasil pemotongan stok dari satu transaksi POS.
@immutable
class PosStockDeductionResult {
  const PosStockDeductionResult({
    required this.deductedByIngredientId,
    required this.updatedIngredients,
    required this.processedProductCount,
  });

  /// Total kuantitas yang dipotong untuk tiap `ingredientId`.
  final Map<String, double> deductedByIngredientId;

  /// Daftar kondisi bahan baku terbaru setelah pemotongan stok.
  final List<IngredientModel> updatedIngredients;

  /// Jumlah baris item pesanan yang berhasil diproses.
  final int processedProductCount;
}

/// Kontrak Integrasi Tim (Anggota 3 - POS):
/// Menyediakan method [deductStockFromOrder] untuk memotong stok bahan baku sesuai resep,
/// mencatat mutasi stok keluar, memicu evaluasi alert stok, serta mengirim log audit opsional.
class PosStockDeductionService {
  const PosStockDeductionService(this._ref);

  final Ref _ref;

  /// Memotong stok bahan baku secara otomatis berdasarkan daftar [items] pesanan POS.
  ///
  /// - Menggabungkan kebutuhan bahan baku dari seluruh resep dalam satu transaksi.
  /// - Mencatat mutasi bertipe `out` untuk setiap bahan yang terpakai.
  /// - Memicu `StockAlertService` agar peringatan stok menipis/habis langsung muncul.
  /// - Memanggil hook opsional `onActivityLogged` untuk Anggota 4.
  Future<PosStockDeductionResult> deductStockFromOrder(
    List<OrderItemInput> items, {
    String? orderReference,
  }) async {
    final validItems = items.where((item) => item.quantity > 0).toList();
    if (validItems.isEmpty) {
      return const PosStockDeductionResult(
        deductedByIngredientId: <String, double>{},
        updatedIngredients: <IngredientModel>[],
        processedProductCount: 0,
      );
    }

    final ProductRepository productRepo = _ref.read(productRepositoryProvider);
    final totalUsageByIngredient = <String, double>{};
    final orderSummaryParts = <String>[];

    for (final orderItem in validItems) {
      final product = await productRepo.getProductById(orderItem.productId);
      final recipes =
          await productRepo.getRecipeByProductId(orderItem.productId);

      if (product != null) {
        orderSummaryParts.add('${orderItem.quantity}x ${product.name}');
      }

      for (final recipe in recipes) {
        final needed = recipe.quantityUsed * orderItem.quantity;
        if (needed <= 0) continue;
        totalUsageByIngredient[recipe.ingredientId] =
            (totalUsageByIngredient[recipe.ingredientId] ?? 0.0) + needed;
      }
    }

    if (totalUsageByIngredient.isEmpty) {
      return PosStockDeductionResult(
        deductedByIngredientId: const <String, double>{},
        updatedIngredients: const <IngredientModel>[],
        processedProductCount: validItems.length,
      );
    }

    final refLabel = (orderReference != null && orderReference.trim().isNotEmpty)
        ? 'POS #${orderReference.trim()}'
        : 'Transaksi POS';
    final detailText = orderSummaryParts.isEmpty
        ? refLabel
        : '$refLabel: ${orderSummaryParts.join(', ')}';

    final stockNotifier = _ref.read(stockProvider.notifier);
    final updatedIngredients = <IngredientModel>[];

    for (final entry in totalUsageByIngredient.entries) {
      final updated = await stockNotifier.deductStockForPos(
        ingredientId: entry.key,
        qty: entry.value,
        note: detailText,
        evaluateAlertImmediately: false,
      );
      updatedIngredients.add(updated);
    }

    await stockNotifier.syncAfterBatchStockUpdate(updatedIngredients);

    emitInventoryActivity(
      _ref,
      action: 'stock.pos_deduct',
      module: 'stock',
      entityId: orderReference ?? 'pos-order',
      description: 'Pemotongan stok otomatis ($detailText).',
      metadata: <String, dynamic>{
        'orderReference': orderReference,
        'items': validItems
            .map((e) => <String, dynamic>{
                  'productId': e.productId,
                  'quantity': e.quantity,
                })
            .toList(),
        'deductedByIngredientId': totalUsageByIngredient,
      },
    );

    return PosStockDeductionResult(
      deductedByIngredientId:
          Map<String, double>.unmodifiable(totalUsageByIngredient),
      updatedIngredients:
          List<IngredientModel>.unmodifiable(updatedIngredients),
      processedProductCount: validItems.length,
    );
  }
}

/// Provider layanan potong stok pesanan untuk modul POS (Anggota 3).
final posStockServiceProvider = Provider<PosStockDeductionService>((ref) {
  return PosStockDeductionService(ref);
});
