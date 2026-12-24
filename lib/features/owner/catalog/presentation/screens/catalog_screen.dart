import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/router.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/utils/format_rupiah.dart';
import '../../../../../core/widgets/empty_state.dart';
import '../../../../../core/widgets/error_retry_view.dart';
import '../../../../../core/widgets/ios_content_frame.dart';
import '../../../../../core/widgets/loading_skeleton.dart';
import '../../../../../core/widgets/motion_widgets.dart';
import '../../../../../core/widgets/product_image_frame.dart';
import '../../../../../core/widgets/status_badge.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/product_category.dart';
import '../providers/catalog_controller.dart';
import '../widgets/category_form_sheet.dart';
import '../widgets/product_form_sheet.dart';

enum _CatalogSegment { products, categories }

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  _CatalogSegment _segment = _CatalogSegment.products;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(catalogControllerProvider.notifier).loadAll();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _addItem() async {
    final state = ref.read(catalogControllerProvider);
    if (_segment == _CatalogSegment.products) {
      if (state.categories.isEmpty) {
        _showSnack(
          'Buat minimal 1 kategori di tab Kategori terlebih dahulu sebelum menambah produk.',
          isError: true,
        );
        setState(() => _segment = _CatalogSegment.categories);
        return;
      }
      final saved = await showProductFormSheet(
        context,
        categories: state.categories,
      );
      if (saved == true && mounted) {
        _showSnack('Produk baru beserta resepnya berhasil ditambahkan.');
      }
    } else {
      final saved = await showCategoryFormSheet(context);
      if (saved == true && mounted) {
        _showSnack('Kategori baru berhasil ditambahkan.');
      }
    }
  }

  Future<void> _confirmDeactivateProduct(Product product) async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text('Nonaktifkan Produk'),
        content: Text(
          product.hasTransactions
              ? '${product.name} sudah memiliki riwayat transaksi sehingga akan dinonaktifkan agar laporan keuangan tetap akurat.'
              : 'Nonaktifkan ${product.name}? Produk tidak akan tampil di POS Kasir.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Nonaktifkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final err = await ref
        .read(catalogControllerProvider.notifier)
        .deactivateProduct(product);
    if (!mounted) return;
    _showSnack(
      err ?? 'Produk ${product.name} telah dinonaktifkan.',
      isError: err != null,
    );
  }

  Future<void> _confirmDeleteProduct(Product product) async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text('Hapus Menu'),
        content: Text(
          product.hasTransactions
              ? 'Hapus menu "${product.name}" dari daftar katalog dan POS? Riwayat transaksi terdahulu tetap aman di laporan keuangan.'
              : 'Yakin ingin menghapus menu "${product.name}" beserta resepnya? Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final err = await ref
        .read(catalogControllerProvider.notifier)
        .deleteProduct(product);
    if (!mounted) return;
    _showSnack(
      err ?? 'Menu ${product.name} berhasil dihapus.',
      isError: err != null,
    );
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.error : AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(catalogControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Produk & Kategori'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: TextButton.icon(
              key: const Key('catalog_add_button'),
              onPressed: _addItem,
              icon: const Icon(CupertinoIcons.add_circled, size: 18),
              label: Text(
                _segment == _CatalogSegment.products ? 'Produk' : 'Kategori',
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: IosContentFrame(
          maxWidth: 1120,
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () =>
                ref.read(catalogControllerProvider.notifier).loadAll(),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.screenMargin),
              children: [
                CupertinoSlidingSegmentedControl<_CatalogSegment>(
                  key: const Key('catalog_segment_control'),
                  groupValue: _segment,
                  backgroundColor: AppColors.secondarySurface,
                  thumbColor: AppColors.surface,
                  onValueChanged: (value) {
                    if (value != null) setState(() => _segment = value);
                  },
                  children: {
                    _CatalogSegment.products: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Produk (${state.products.length})',
                        style: AppTypography.labelMd(
                          color: _segment == _CatalogSegment.products
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                    _CatalogSegment.categories: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Kategori (${state.categories.length})',
                        style: AppTypography.labelMd(
                          color: _segment == _CatalogSegment.categories
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                if (state.isLoading && state.products.isEmpty)
                  const SkeletonListView(itemCount: 4, itemHeight: 112)
                else if (state.errorMessage != null && state.products.isEmpty)
                  ErrorRetryView(
                    message: state.errorMessage!,
                    onRetry: () =>
                        ref.read(catalogControllerProvider.notifier).loadAll(),
                  )
                else if (_segment == _CatalogSegment.products)
                  _buildProductsSection(state)
                else
                  _buildCategoriesSection(state),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProductsSection(CatalogState state) {
    final products = state.filteredProducts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('catalog_search_field'),
          controller: _searchController,
          onChanged: (v) =>
              ref.read(catalogControllerProvider.notifier).setSearchQuery(v),
          decoration: const InputDecoration(
            fillColor: AppColors.surface,
            hintText: 'Cari nama menu, kategori, atau SKU...',
            prefixIcon: Icon(
              CupertinoIcons.search,
              size: 19,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.gutter),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: ChoiceChip(
                  label: const Text('Semua'),
                  selected: state.selectedCategoryId == null,
                  onSelected: (_) => ref
                      .read(catalogControllerProvider.notifier)
                      .setCategoryFilter(null),
                ),
              ),
              for (final cat in state.categories)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    label: Text(cat.name),
                    selected: state.selectedCategoryId == cat.id,
                    onSelected: (_) => ref
                        .read(catalogControllerProvider.notifier)
                        .setCategoryFilter(cat.id),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (products.isEmpty)
          EmptyState(
            icon: CupertinoIcons.cube_box,
            title: 'Produk Tidak Ditemukan',
            subtitle:
                'Tambahkan menu kopi atau ubah filter pencarian untuk melihat daftar produk.',
            actionLabel: 'Tambah Produk',
            onAction: _addItem,
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 780 ? 2 : 1;
              const spacing = AppSpacing.gutter;
              final cardWidth =
                  (constraints.maxWidth - (spacing * (columns - 1))) / columns;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (int i = 0; i < products.length; i++)
                    SizedBox(
                      width: cardWidth,
                      child: StaggeredListItem(
                        index: i,
                        child: _ProductCard(
                          product: products[i],
                          onToggleAvailable: (val) async {
                            final err = await ref
                                .read(catalogControllerProvider.notifier)
                                .toggleAvailability(products[i], val);
                            if (err != null && mounted) {
                              _showSnack(err, isError: true);
                            }
                          },
                          onEdit: () async {
                            final saved = await showProductFormSheet(
                              context,
                              categories: state.categories,
                              product: products[i],
                            );
                            if (saved == true && mounted) {
                              _showSnack(
                                'Produk ${products[i].name} diperbarui.',
                              );
                            }
                          },
                          onRecipe: () => context.push(
                            AppRoutes.ownerProductRecipePath(products[i].id),
                          ),
                          onDeactivate: () =>
                              _confirmDeactivateProduct(products[i]),
                          onDelete: () => _confirmDeleteProduct(products[i]),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _buildCategoriesSection(CatalogState state) {
    if (state.categories.isEmpty) {
      return EmptyState(
        icon: CupertinoIcons.tag,
        title: 'Belum Ada Kategori',
        subtitle: 'Buat kategori seperti Coffee dan Non-Coffee.',
        actionLabel: 'Tambah Kategori',
        onAction: _addItem,
      );
    }

    return Column(
      children: [
        for (final category in state.categories) ...[
          _CategoryCard(
            category: category,
            onEdit: () async {
              final saved = await showCategoryFormSheet(
                context,
                category: category,
              );
              if (saved == true && mounted) {
                _showSnack('Kategori ${category.name} diperbarui.');
              }
            },
          ),
          const SizedBox(height: AppSpacing.gutter),
        ],
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.onToggleAvailable,
    required this.onEdit,
    required this.onRecipe,
    required this.onDeactivate,
    required this.onDelete,
  });

  final Product product;
  final ValueChanged<bool> onToggleAvailable;
  final VoidCallback onEdit;
  final VoidCallback onRecipe;
  final VoidCallback onDeactivate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final hasMargin = product.estimatedHpp > 0;
    final marginPct = product.grossMarginPercent;

    return Card(
      key: Key('product_card_${product.id}'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Bingkai gambar 1:1 proporsional & tajam (88x88)
                SizedBox(
                  width: 88,
                  height: 88,
                  child: ProductImageFrame(
                    localImageBytes: product.localImageBytes,
                    imageUrl: product.imageUrl,
                    borderRadius: AppRadius.card,
                    placeholderIconSize: 34,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              product.name,
                              style: AppTypography.titleSm(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          StatusBadge(
                            label: !product.isActive
                                ? 'Nonaktif'
                                : product.isAvailable
                                    ? 'Tersedia'
                                    : 'Habis',
                            tone: !product.isActive
                                ? StatusBadgeTone.error
                                : product.isAvailable
                                    ? StatusBadgeTone.success
                                    : StatusBadgeTone.warning,
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${product.categoryName}${product.sku != null ? ' • ${product.sku}' : ''}',
                        style: AppTypography.labelSm(
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (product.description != null &&
                          product.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          product.description!,
                          style: AppTypography.labelSm(
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            FormatRupiah.format(product.price),
                            style: AppTypography.labelLg(
                              color: AppColors.primary,
                            ).tabular,
                          ),
                          if (hasMargin)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.secondarySurface,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.base),
                              ),
                              child: Text(
                                'HPP ${FormatRupiah.format(product.estimatedHpp)} • ${marginPct.toStringAsFixed(0)}%',
                                style: AppTypography.labelSm(
                                  color: AppColors.secondaryDark,
                                ).tabular,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.gutter),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      TextButton.icon(
                        key: Key('product_recipe_button_${product.id}'),
                        onPressed: onRecipe,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(
                          CupertinoIcons.list_bullet_below_rectangle,
                          size: 15,
                        ),
                        label: const Text('Resep'),
                      ),
                      TextButton.icon(
                        key: Key('product_edit_button_${product.id}'),
                        onPressed: onEdit,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(CupertinoIcons.pencil, size: 15),
                        label: const Text('Ubah'),
                      ),
                      if (product.isActive)
                        TextButton(
                          key: Key('product_deactivate_button_${product.id}'),
                          onPressed: onDeactivate,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.warning,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Nonaktifkan'),
                        ),
                      TextButton.icon(
                        key: Key('product_delete_button_${product.id}'),
                        onPressed: onDelete,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.error,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(CupertinoIcons.trash, size: 15),
                        label: const Text('Hapus'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                CupertinoSwitch(
                  key: Key('product_avail_switch_${product.id}'),
                  value: product.isAvailable,
                  activeTrackColor: AppColors.success,
                  onChanged: product.isActive ? onToggleAvailable : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.onEdit,
  });

  final ProductCategory category;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: Key('category_card_${category.id}'),
      child: ListTile(
        title: Row(
          children: [
            Expanded(
              child: Text(category.name, style: AppTypography.titleSm()),
            ),
            StatusBadge(
              label: category.isActive ? 'Aktif' : 'Nonaktif',
              tone: category.isActive
                  ? StatusBadgeTone.success
                  : StatusBadgeTone.neutral,
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${category.productsCount} produk${category.description != null ? ' • ${category.description}' : ''}',
            style: AppTypography.labelMd(),
          ),
        ),
        trailing: IconButton(
          key: Key('category_edit_button_${category.id}'),
          icon: const Icon(CupertinoIcons.pencil, color: AppColors.info),
          onPressed: onEdit,
        ),
      ),
    );
  }
}
