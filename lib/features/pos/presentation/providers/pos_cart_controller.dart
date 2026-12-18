import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../owner/catalog/domain/entities/product.dart';
import '../../domain/entities/pos_entities.dart';

class PosCartState {
  const PosCartState({
    this.items = const [],
    this.taxEnabled = true,
    this.taxPercent = 10,
    this.discountPercent = 0,
  });

  final List<CartItem> items;
  final bool taxEnabled;
  final double taxPercent;
  final double discountPercent;

  bool get isEmpty => items.isEmpty;

  int get totalItems => items.fold<int>(0, (sum, i) => sum + i.quantity);

  double get subtotal =>
      items.fold<double>(0, (sum, i) => sum + i.lineSubtotal);

  double get estimatedDiscount =>
      (subtotal * discountPercent.clamp(0, 100) / 100).roundToDouble();

  double get _afterDiscount => subtotal - estimatedDiscount;

  double get estimatedTax => taxEnabled
      ? (_afterDiscount * taxPercent.clamp(0, 100) / 100).roundToDouble()
      : 0;

  double get estimatedTotal => _afterDiscount + estimatedTax;

  int quantityOf(int productId) {
    for (final item in items) {
      if (item.product.id == productId) return item.quantity;
    }
    return 0;
  }

  PosCartState copyWith({
    List<CartItem>? items,
    bool? taxEnabled,
    double? taxPercent,
    double? discountPercent,
  }) {
    return PosCartState(
      items: items ?? this.items,
      taxEnabled: taxEnabled ?? this.taxEnabled,
      taxPercent: taxPercent ?? this.taxPercent,
      discountPercent: discountPercent ?? this.discountPercent,
    );
  }
}

class PosCartController extends Notifier<PosCartState> {
  @override
  PosCartState build() => const PosCartState();

  void addProduct(Product product) {
    if (!product.isActive || !product.isAvailable) return;
    final idx = state.items.indexWhere((i) => i.product.id == product.id);
    if (idx == -1) {
      state = state.copyWith(
        items: [...state.items, CartItem(product: product, quantity: 1)],
      );
    } else {
      final updated = [...state.items];
      updated[idx] = updated[idx].copyWith(quantity: updated[idx].quantity + 1);
      state = state.copyWith(items: updated);
    }
  }

  void increment(int productId) {
    final idx = state.items.indexWhere((i) => i.product.id == productId);
    if (idx == -1) return;
    final updated = [...state.items];
    updated[idx] = updated[idx].copyWith(quantity: updated[idx].quantity + 1);
    state = state.copyWith(items: updated);
  }

  void decrement(int productId) {
    final idx = state.items.indexWhere((i) => i.product.id == productId);
    if (idx == -1) return;
    final current = state.items[idx];
    if (current.quantity <= 1) {
      removeItem(productId);
      return;
    }
    final updated = [...state.items];
    updated[idx] = current.copyWith(quantity: current.quantity - 1);
    state = state.copyWith(items: updated);
  }

  void removeItem(int productId) {
    state = state.copyWith(
      items: state.items.where((i) => i.product.id != productId).toList(),
    );
  }

  void setDiscountPercent(double percent) {
    state = state.copyWith(discountPercent: percent.clamp(0, 100));
  }

  void configureTax({required bool enabled, required double percent}) {
    state = state.copyWith(taxEnabled: enabled, taxPercent: percent);
  }

  void clearCart() {
    state = state.copyWith(items: const [], discountPercent: 0);
  }
}

final posCartControllerProvider =
    NotifierProvider<PosCartController, PosCartState>(PosCartController.new);
