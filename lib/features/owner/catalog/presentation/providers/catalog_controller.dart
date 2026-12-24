import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/errors/api_exception.dart';
import '../../../inventory/data/repositories/inventory_repository_impl.dart';
import '../../../inventory/domain/repositories/inventory_repository.dart';
import '../../data/repositories/catalog_repository_impl.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/product_category.dart';
import '../../domain/repositories/catalog_repository.dart';

class CatalogState {
  const CatalogState({
    this.categories = const [],
    this.products = const [],
    this.isLoading = false,
    this.isSubmitting = false,
    this.searchQuery = '',
    this.selectedCategoryId,
    this.errorMessage,
    this.formErrorMessage,
  });

  final List<ProductCategory> categories;
  final List<Product> products;
  final bool isLoading;
  final bool isSubmitting;
  final String searchQuery;
  final int? selectedCategoryId;
  final String? errorMessage;
  final String? formErrorMessage;

  List<Product> get filteredProducts {
    final query = searchQuery.trim().toLowerCase();
    return products.where((p) {
      if (selectedCategoryId != null && p.categoryId != selectedCategoryId) {
        return false;
      }
      if (query.isEmpty) return true;
      return p.name.toLowerCase().contains(query) ||
          p.categoryName.toLowerCase().contains(query) ||
          (p.sku?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  CatalogState copyWith({
    List<ProductCategory>? categories,
    List<Product>? products,
    bool? isLoading,
    bool? isSubmitting,
    String? searchQuery,
    int? selectedCategoryId,
    bool clearSelectedCategory = false,
    String? errorMessage,
    bool clearError = false,
    String? formErrorMessage,
    bool clearFormError = false,
  }) {
    return CatalogState(
      categories: categories ?? this.categories,
      products: products ?? this.products,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedCategoryId: clearSelectedCategory
          ? null
          : (selectedCategoryId ?? this.selectedCategoryId),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      formErrorMessage:
          clearFormError ? null : (formErrorMessage ?? this.formErrorMessage),
    );
  }
}

class CatalogController extends Notifier<CatalogState> {
  late CatalogRepository _repository;
  late InventoryRepository _inventoryRepository;

  @override
  CatalogState build() {
    _repository = ref.watch(catalogRepositoryProvider);
    _inventoryRepository = ref.watch(inventoryRepositoryProvider);
    return const CatalogState();
  }

  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final results = await Future.wait([
        _repository.getCategories(),
        _repository.getProducts(),
      ]);
      state = state.copyWith(
        categories: results[0] as List<ProductCategory>,
        products: results[1] as List<Product>,
        isLoading: false,
        clearError: true,
      );
    } on ApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memuat data produk dan kategori.',
      );
    }
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setCategoryFilter(int? categoryId) {
    if (categoryId == null) {
      state = state.copyWith(clearSelectedCategory: true);
    } else {
      state = state.copyWith(selectedCategoryId: categoryId);
    }
  }

  void clearFormError() {
    if (state.formErrorMessage != null) {
      state = state.copyWith(clearFormError: true);
    }
  }

  Future<bool> createCategory({
    required String name,
    String? description,
    bool isActive = true,
  }) async {
    state = state.copyWith(isSubmitting: true, clearFormError: true);
    try {
      await _repository.createCategory(
        name: name,
        description: description,
        isActive: isActive,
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
        formErrorMessage: 'Gagal menambahkan kategori.',
      );
      return false;
    }
  }

  Future<bool> updateCategory({
    required int id,
    required String name,
    String? description,
    required bool isActive,
  }) async {
    state = state.copyWith(isSubmitting: true, clearFormError: true);
    try {
      await _repository.updateCategory(
        id: id,
        name: name,
        description: description,
        isActive: isActive,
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
        formErrorMessage: 'Gagal memperbarui kategori.',
      );
      return false;
    }
  }

  Future<bool> createProduct({
    required int categoryId,
    required String name,
    required double price,
    required List<({int ingredientId, double quantity})> recipeItems,
    String? sku,
    String? description,
    bool isAvailable = true,
    SelectedUploadImage? image,
  }) async {
    if (recipeItems.isEmpty) {
      state = state.copyWith(
        formErrorMessage:
            'Masukkan minimal 1 bahan baku resep terlebih dahulu sebelum membuat produk.',
      );
      return false;
    }

    state = state.copyWith(isSubmitting: true, clearFormError: true);
    try {
      final created = await _repository.createProduct(
        categoryId: categoryId,
        name: name,
        price: price,
        sku: sku,
        description: description,
        isAvailable: isAvailable,
        image: image,
      );
      await _inventoryRepository.saveProductRecipe(
        productId: created.id,
        items: recipeItems,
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
        formErrorMessage: 'Gagal menambahkan produk.',
      );
      return false;
    }
  }

  Future<bool> updateProduct({
    required int id,
    required int categoryId,
    required String name,
    required double price,
    String? sku,
    String? description,
    required bool isAvailable,
    required bool isActive,
    SelectedUploadImage? image,
  }) async {
    state = state.copyWith(isSubmitting: true, clearFormError: true);
    try {
      await _repository.updateProduct(
        id: id,
        categoryId: categoryId,
        name: name,
        price: price,
        sku: sku,
        description: description,
        isAvailable: isAvailable,
        isActive: isActive,
        image: image,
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
        formErrorMessage: 'Gagal memperbarui produk.',
      );
      return false;
    }
  }

  Future<String?> toggleAvailability(Product product, bool nextValue) async {
    try {
      final updated = await _repository.toggleProductAvailability(
        id: product.id,
        isAvailable: nextValue,
      );
      state = state.copyWith(
        products: state.products
            .map((p) => p.id == product.id ? updated : p)
            .toList(),
      );
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Gagal mengubah ketersediaan produk.';
    }
  }

  Future<String?> deactivateProduct(Product product) async {
    try {
      final updated = await _repository.deactivateProduct(product.id);
      state = state.copyWith(
        products: state.products
            .map((p) => p.id == product.id ? updated : p)
            .toList(),
      );
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Gagal menonaktifkan produk.';
    }
  }

  Future<String?> deleteProduct(Product product) async {
    try {
      await _repository.deleteProduct(product.id);
      await loadAll();
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Gagal menghapus produk.';
    }
  }
}

final catalogControllerProvider =
    NotifierProvider<CatalogController, CatalogState>(CatalogController.new);
