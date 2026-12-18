import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/errors/api_exception.dart';
import '../../data/repositories/inventory_repository_impl.dart';
import '../../domain/entities/inventory_entities.dart';
import '../../domain/repositories/inventory_repository.dart';

class InventoryState {
  const InventoryState({
    this.ingredients = const [],
    this.movements = const [],
    this.isLoading = false,
    this.isSubmitting = false,
    this.searchQuery = '',
    this.onlyLowStock = false,
    this.movementTypeFilter,
    this.movementDaysRange,
    this.errorMessage,
    this.formErrorMessage,
  });

  final List<Ingredient> ingredients;
  final List<StockMovement> movements;
  final bool isLoading;
  final bool isSubmitting;
  final String searchQuery;
  final bool onlyLowStock;
  final StockMovementType? movementTypeFilter;
  final int? movementDaysRange; // null = all, 7, 30
  final String? errorMessage;
  final String? formErrorMessage;

  int get lowStockCount => ingredients.where((i) => i.isLowStock).length;

  List<Ingredient> get filteredIngredients {
    final q = searchQuery.trim().toLowerCase();
    return ingredients.where((i) {
      if (onlyLowStock && !i.isLowStock) return false;
      if (q.isEmpty) return true;
      return i.name.toLowerCase().contains(q) ||
          i.unit.label.toLowerCase().contains(q);
    }).toList();
  }

  InventoryState copyWith({
    List<Ingredient>? ingredients,
    List<StockMovement>? movements,
    bool? isLoading,
    bool? isSubmitting,
    String? searchQuery,
    bool? onlyLowStock,
    StockMovementType? movementTypeFilter,
    bool clearMovementType = false,
    int? movementDaysRange,
    bool clearMovementDays = false,
    String? errorMessage,
    bool clearError = false,
    String? formErrorMessage,
    bool clearFormError = false,
  }) {
    return InventoryState(
      ingredients: ingredients ?? this.ingredients,
      movements: movements ?? this.movements,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      searchQuery: searchQuery ?? this.searchQuery,
      onlyLowStock: onlyLowStock ?? this.onlyLowStock,
      movementTypeFilter: clearMovementType
          ? null
          : (movementTypeFilter ?? this.movementTypeFilter),
      movementDaysRange: clearMovementDays
          ? null
          : (movementDaysRange ?? this.movementDaysRange),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      formErrorMessage:
          clearFormError ? null : (formErrorMessage ?? this.formErrorMessage),
    );
  }
}

class InventoryController extends Notifier<InventoryState> {
  late InventoryRepository _repository;

  @override
  InventoryState build() {
    _repository = ref.watch(inventoryRepositoryProvider);
    return const InventoryState();
  }

  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final now = DateTime.now();
      final startDate = state.movementDaysRange == null
          ? null
          : now.subtract(Duration(days: state.movementDaysRange!));
      final results = await Future.wait([
        _repository.getIngredients(),
        _repository.getStockMovements(
          type: state.movementTypeFilter,
          startDate: startDate,
          endDate: startDate == null ? null : now,
        ),
      ]);
      state = state.copyWith(
        ingredients: results[0] as List<Ingredient>,
        movements: results[1] as List<StockMovement>,
        isLoading: false,
        clearError: true,
      );
    } on ApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memuat data bahan baku dan riwayat stok.',
      );
    }
  }

  Future<void> reloadMovements() async {
    try {
      final now = DateTime.now();
      final startDate = state.movementDaysRange == null
          ? null
          : now.subtract(Duration(days: state.movementDaysRange!));
      final movements = await _repository.getStockMovements(
        type: state.movementTypeFilter,
        startDate: startDate,
        endDate: startDate == null ? null : now,
      );
      state = state.copyWith(movements: movements);
    } catch (_) {
      // Keep current list on filter refresh error
    }
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void toggleOnlyLowStock(bool value) {
    state = state.copyWith(onlyLowStock: value);
  }

  Future<void> setMovementTypeFilter(StockMovementType? type) async {
    if (type == null) {
      state = state.copyWith(clearMovementType: true);
    } else {
      state = state.copyWith(movementTypeFilter: type);
    }
    await reloadMovements();
  }

  Future<void> setMovementDaysRange(int? days) async {
    if (days == null) {
      state = state.copyWith(clearMovementDays: true);
    } else {
      state = state.copyWith(movementDaysRange: days);
    }
    await reloadMovements();
  }

  void clearFormError() {
    if (state.formErrorMessage != null) {
      state = state.copyWith(clearFormError: true);
    }
  }

  Future<bool> createIngredient({
    required String name,
    required IngredientUnit unit,
    required double currentStock,
    required double minStock,
    required double costPerUnit,
  }) async {
    state = state.copyWith(isSubmitting: true, clearFormError: true);
    try {
      await _repository.createIngredient(
        name: name,
        unit: unit,
        currentStock: currentStock,
        minStock: minStock,
        costPerUnit: costPerUnit,
      );
      await loadAll();
      state = state.copyWith(isSubmitting: false);
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: 'Gagal menambahkan bahan baku.',
      );
      return false;
    }
  }

  Future<bool> updateIngredient({
    required int id,
    required String name,
    required IngredientUnit unit,
    required double minStock,
    required double costPerUnit,
  }) async {
    state = state.copyWith(isSubmitting: true, clearFormError: true);
    try {
      await _repository.updateIngredient(
        id: id,
        name: name,
        unit: unit,
        minStock: minStock,
        costPerUnit: costPerUnit,
      );
      await loadAll();
      state = state.copyWith(isSubmitting: false);
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: 'Gagal memperbarui bahan baku.',
      );
      return false;
    }
  }

  Future<bool> restockIngredient({
    required int ingredientId,
    required double quantity,
    double? unitCost,
    String? notes,
  }) async {
    state = state.copyWith(isSubmitting: true, clearFormError: true);
    try {
      await _repository.restockIngredient(
        ingredientId: ingredientId,
        quantity: quantity,
        unitCost: unitCost,
        notes: notes,
      );
      await loadAll();
      state = state.copyWith(isSubmitting: false);
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: 'Gagal menambah stok bahan baku.',
      );
      return false;
    }
  }

  Future<bool> adjustIngredientStock({
    required int ingredientId,
    required double newStock,
    required String reason,
  }) async {
    state = state.copyWith(isSubmitting: true, clearFormError: true);
    try {
      await _repository.adjustIngredientStock(
        ingredientId: ingredientId,
        newStock: newStock,
        reason: reason,
      );
      await loadAll();
      state = state.copyWith(isSubmitting: false);
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: 'Gagal menyimpan penyesuaian stok.',
      );
      return false;
    }
  }
}

final inventoryControllerProvider =
    NotifierProvider<InventoryController, InventoryState>(
  InventoryController.new,
);
