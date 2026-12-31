import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../stock/widgets/inventory_design_tokens.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';
import '../providers/product_providers.dart';
import '../repositories/product_repository.dart';
import '../widgets/category_card.dart';
import '../widgets/category_form_sheet.dart';
import '../widgets/product_card.dart';
import '../widgets/product_form_sheet.dart';
import '../widgets/recipe_editor_section.dart';

enum _ProductsMainTab { products, categories }

/// Layar utama modul Produk, Kategori & Resep HPP (Fase 5 — LIMA Coffee).
///
/// Mengikuti kedua layar Figma `Produk & Kategori` (`3:1099` & `4:1243`):
/// - Top bar terpusat `Produk & Kategori` + tombol dinamis `+ Produk` / `+ Kategori`
/// - iOS Segmented Control `Produk (N)` | `Kategori (N)`
/// - Tab Produk: Search bar, horizontal category chips (`Semua`, dst.), kartu produk lengkap
/// - Tab Kategori: Daftar kartu kategori + jumlah produk + toggle aktif/nonaktif + form tambah/edit/hapus
class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  _ProductsMainTab _activeTab = _ProductsMainTab.products;
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(productSearchQueryProvider),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);

    final productCount = productsAsync.asData?.value.length ?? 0;
    final categoryCount = categoriesAsync.asData?.value.length ?? 0;

    return Scaffold(
      backgroundColor: InventoryColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            // Top Bar sesuai Figma (tombol kanan berubah mengikuti tab aktif)
            _ProductsTopBar(
              actionLabel:
                  _activeTab == _ProductsMainTab.products ? 'Produk' : 'Kategori',
              onActionTap: () {
                if (_activeTab == _ProductsMainTab.products) {
                  showProductFormSheet(context);
                } else {
                  showCategoryFormSheet(context);
                }
              },
            ),

            // iOS Segmented Control: Produk (N) | Kategori (N)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
              child: _ProductsSegmentedControl(
                activeTab: _activeTab,
                productCount: productCount,
                categoryCount: categoryCount,
                onChanged: (tab) => setState(() => _activeTab = tab),
              ),
            ),

            // Konten sesuai Tab Aktif
            Expanded(
              child: _activeTab == _ProductsMainTab.products
                  ? _ProductsTabBody(
                      searchController: _searchController,
                      onSearchChanged: (value) {
                        ref
                            .read(productSearchQueryProvider.notifier)
                            .setQuery(value);
                        setState(() {});
                      },
                      onClearSearch: () {
                        _searchController.clear();
                        ref.read(productSearchQueryProvider.notifier).clear();
                        setState(() {});
                      },
                    )
                  : const _CategoriesTabBody(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductsTopBar extends StatelessWidget {
  const _ProductsTopBar({
    required this.actionLabel,
    required this.onActionTap,
  });

  final String actionLabel;
  final VoidCallback onActionTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Center(
              child: Text(
                'Produk & Kategori',
                style: InventoryTextStyles.navTitle(),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onActionTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.add_circle_outline_rounded,
                        size: 20,
                        color: InventoryColors.iosBlue,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        actionLabel,
                        style: InventoryTextStyles.navAction(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductsSegmentedControl extends StatelessWidget {
  const _ProductsSegmentedControl({
    required this.activeTab,
    required this.productCount,
    required this.categoryCount,
    required this.onChanged,
  });

  final _ProductsMainTab activeTab;
  final int productCount;
  final int categoryCount;
  final ValueChanged<_ProductsMainTab> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: InventoryColors.warmBeige,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SegmentButton(
              label: 'Produk ($productCount)',
              isActive: activeTab == _ProductsMainTab.products,
              onTap: () => onChanged(_ProductsMainTab.products),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentButton(
              label: 'Kategori ($categoryCount)',
              isActive: activeTab == _ProductsMainTab.categories,
              onTap: () => onChanged(_ProductsMainTab.categories),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive ? InventoryColors.cardSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: isActive
              ? Border.all(color: InventoryColors.segmentActiveBorder, width: 1)
              : null,
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: InventoryTextStyles.text(
            fontSize: 13,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
            color: isActive
                ? InventoryColors.textPrimary
                : InventoryColors.textSecondary,
            height: 18 / 13,
            tabular: true,
          ),
        ),
      ),
    );
  }
}

class _ProductsTabBody extends ConsumerWidget {
  const _ProductsTabBody({
    required this.searchController,
    required this.onSearchChanged,
    required this.onClearSearch,
  });

  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;

  Future<void> _confirmDeleteProduct(
    BuildContext context,
    WidgetRef ref,
    ProductModel product,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: InventoryColors.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: Text('Hapus Produk?', style: InventoryTextStyles.navTitle()),
        content: Text(
          'Produk "${product.name}" beserta komposisi resepnya akan dihapus permanen.',
          style: InventoryTextStyles.text(
            fontSize: 14,
            color: InventoryColors.textSecondary,
            height: 20 / 14,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Batal',
              style: InventoryTextStyles.text(
                fontWeight: FontWeight.w600,
                color: InventoryColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Hapus',
              style: InventoryTextStyles.text(
                fontWeight: FontWeight.w700,
                color: InventoryColors.criticalText,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(productsProvider.notifier).deleteProduct(product.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: InventoryColors.primaryEspresso,
          content: Text(
            'Produk "${product.name}" telah dihapus.',
            style: InventoryTextStyles.text(color: Colors.white),
          ),
        ),
      );
    } on ProductRepositoryException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: InventoryColors.criticalText,
          content: Text(
            e.message,
            style: InventoryTextStyles.text(color: Colors.white),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsProvider);
    final categories =
        ref.watch(categoriesProvider).asData?.value ?? const <CategoryModel>[];
    final selectedCategoryId = ref.watch(selectedCategoryFilterProvider);
    final categoryMap = ref.watch(categoryMapProvider);
    final filteredProducts = ref.watch(filteredProductsProvider);

    return Column(
      children: <Widget>[
        // Search Bar (48px sesuai Figma)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: InventoryColors.cardSurface,
              borderRadius: BorderRadius.circular(InventoryRadii.input),
              border: Border.all(color: InventoryColors.inputBorder, width: 1),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: InventoryColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: searchController,
                    onChanged: onSearchChanged,
                    style: InventoryTextStyles.text(
                      fontSize: 15,
                      color: InventoryColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Cari nama menu, kategori, atau SKU...',
                      hintStyle: InventoryTextStyles.text(
                        fontSize: 15,
                        color: InventoryColors.textSecondary,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                if (searchController.text.isNotEmpty)
                  GestureDetector(
                    onTap: onClearSearch,
                    child: const Icon(
                      Icons.cancel_rounded,
                      size: 17,
                      color: InventoryColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ),

        // Horizontal Chip Filter Kategori (36px pill sesuai Figma)
        SizedBox(
          height: 36,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: categories.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final isAll = index == 0;
              final category = isAll ? null : categories[index - 1];
              final isSelected = isAll
                  ? selectedCategoryId == null
                  : selectedCategoryId == category?.id;

              return GestureDetector(
                onTap: () => ref
                    .read(selectedCategoryFilterProvider.notifier)
                    .selectCategory(category?.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 36,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? InventoryColors.primaryEspresso
                        : InventoryColors.warmBeige,
                    borderRadius: BorderRadius.circular(InventoryRadii.pill),
                  ),
                  child: Text(
                    isAll ? 'Semua' : category!.name,
                    style: InventoryTextStyles.text(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: isSelected
                          ? Colors.white
                          : InventoryColors.textPrimary,
                      height: 18 / 13,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),

        // Daftar Produk
        Expanded(
          child: productsAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator.adaptive(),
            ),
            error: (err, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Gagal memuat daftar produk: $err',
                  textAlign: TextAlign.center,
                  style: InventoryTextStyles.text(
                    color: InventoryColors.criticalText,
                  ),
                ),
              ),
            ),
            data: (_) {
              final hasActiveFilter =
                  ref.watch(productSearchQueryProvider).trim().isNotEmpty ||
                      selectedCategoryId != null;

              if (filteredProducts.isEmpty) {
                return _ProductsEmptyState(
                  icon: Icons.coffee_outlined,
                  title: hasActiveFilter
                      ? 'Produk Tidak Ditemukan'
                      : 'Belum Ada Produk',
                  subtitle: hasActiveFilter
                      ? 'Coba ubah kata kunci pencarian atau pilih kategori lain.'
                      : 'Tambahkan menu produk pertama lengkap dengan resep HPP-nya.',
                  actionLabel: hasActiveFilter ? 'Reset Filter' : 'Tambah Produk',
                  onAction: () {
                    if (hasActiveFilter) {
                      onClearSearch();
                      ref
                          .read(selectedCategoryFilterProvider.notifier)
                          .selectCategory(null);
                    } else {
                      showProductFormSheet(context);
                    }
                  },
                );
              }

              return RefreshIndicator(
                color: InventoryColors.primaryEspresso,
                onRefresh: () async {
                  await ref.read(productsProvider.notifier).refresh();
                  await ref.read(recipesProvider.notifier).refresh();
                },
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: filteredProducts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (context, index) {
                    final product = filteredProducts[index];
                    final recipes =
                        ref.watch(recipeByProductProvider(product.id));
                    final categoryName =
                        categoryMap[product.categoryId]?.name ?? 'Tanpa Kategori';

                    return ProductCard(
                      product: product,
                      categoryName: categoryName,
                      recipeItemCount: recipes.length,
                      onRecipeTap: () => showRecipeEditorSheet(
                        context,
                        product: product,
                        initialRecipes: recipes,
                      ),
                      onEditTap: () => showProductFormSheet(
                        context,
                        existingProduct: product,
                        initialRecipes: recipes,
                      ),
                      onToggleActive: () => ref
                          .read(productsProvider.notifier)
                          .toggleProductActive(product.id),
                      onDeleteTap: () =>
                          _confirmDeleteProduct(context, ref, product),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CategoriesTabBody extends ConsumerWidget {
  const _CategoriesTabBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final countByCategory = ref.watch(productCountByCategoryProvider);

    return categoriesAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator.adaptive(),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Gagal memuat kategori: $err',
            textAlign: TextAlign.center,
            style: InventoryTextStyles.text(
              color: InventoryColors.criticalText,
            ),
          ),
        ),
      ),
      data: (categories) {
        if (categories.isEmpty) {
          return _ProductsEmptyState(
            icon: Icons.category_outlined,
            title: 'Belum Ada Kategori',
            subtitle:
                'Buat kategori menu seperti Coffee, Non-Coffee, atau Signature untuk mengelompokkan produk.',
            actionLabel: 'Tambah Kategori',
            onAction: () => showCategoryFormSheet(context),
          );
        }

        return RefreshIndicator(
          color: InventoryColors.primaryEspresso,
          onRefresh: () => ref.read(categoriesProvider.notifier).refresh(),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final category = categories[index];
              final linkedCount = countByCategory[category.id] ?? 0;

              return CategoryCard(
                category: category,
                productCount: linkedCount,
                onToggleActive: () => ref
                    .read(categoriesProvider.notifier)
                    .toggleCategoryActive(category.id),
                onEditTap: () => showCategoryFormSheet(
                  context,
                  existingCategory: category,
                  linkedProductCount: linkedCount,
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ProductsEmptyState extends StatelessWidget {
  const _ProductsEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: InventoryColors.warmBeige,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                icon,
                size: 28,
                color: InventoryColors.warmIconBrown,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: InventoryTextStyles.text(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: InventoryTextStyles.text(
                fontSize: 13,
                color: InventoryColors.textSecondary,
                height: 18 / 13,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: InventoryColors.primaryEspresso,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(InventoryRadii.input),
                ),
              ),
              onPressed: onAction,
              child: Text(
                actionLabel,
                style: InventoryTextStyles.text(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
