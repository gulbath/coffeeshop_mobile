import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/utils/format_rupiah.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_retry_view.dart';
import '../../../../core/widgets/loading_skeleton.dart';
import '../../../../core/widgets/motion_widgets.dart';
import '../../../../core/widgets/roast_ledger_logo.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../owner/catalog/domain/entities/product.dart';
import '../../../owner/catalog/presentation/providers/catalog_controller.dart';
import '../../data/repositories/pos_repository_impl.dart';
import '../../domain/entities/pos_entities.dart';
import '../providers/pos_cart_controller.dart';
import '../widgets/pos_cart_panel.dart';

class PosScreen extends ConsumerStatefulWidget {
  const PosScreen({super.key});

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  final _searchController = TextEditingController();
  bool _isCreatingQris = false;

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

  void _openCashCheckout() {
    context.push(AppRoutes.posCashPayment);
  }

  Future<void> _startQrisCheckout() async {
    final cart = ref.read(posCartControllerProvider);
    if (cart.isEmpty || _isCreatingQris) return;

    setState(() => _isCreatingQris = true);
    try {
      final tx = await ref.read(posRepositoryProvider).createTransaction(
            items: cart.items
                .map(
                  (i) => (productId: i.product.id, quantity: i.quantity),
                )
                .toList(),
            paymentMethod: PaymentMethod.qris,
            discountPercent:
                cart.discountPercent > 0 ? cart.discountPercent : null,
          );
      if (!mounted) return;
      ref.read(posCartControllerProvider.notifier).clearCart();
      setState(() => _isCreatingQris = false);
      context.push(AppRoutes.posQrisPaymentPath(tx.id), extra: tx);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _isCreatingQris = false);
      _showSnack(error.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isCreatingQris = false);
      _showSnack('Gagal membuat tagihan QRIS. Coba lagi.', isError: true);
    }
  }

  void _openMobileCartSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: 0.85,
        child: PosCartPanel(
          isBottomSheet: true,
          isCreatingQris: _isCreatingQris,
          onPayCash: () {
            Navigator.of(sheetContext).pop();
            _openCashCheckout();
          },
          onPayQris: () {
            Navigator.of(sheetContext).pop();
            _startQrisCheckout();
          },
        ),
      ),
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: isError ? AppColors.error : AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final catalogState = ref.watch(catalogControllerProvider);
    final cart = ref.watch(posCartControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('POS Kasir'),
        actions: [
          IconButton(
            tooltip: 'Muat Ulang Menu',
            icon: const Icon(CupertinoIcons.refresh, size: 20),
            onPressed: () =>
                ref.read(catalogControllerProvider.notifier).loadAll(),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isSplitScreen = !AppBreakpoints.isMobile(constraints.maxWidth);

            final catalogBody = _buildCatalogArea(
              catalogState: catalogState,
              cart: cart,
              isSplitScreen: isSplitScreen,
              availableWidth:
                  isSplitScreen ? constraints.maxWidth * 0.65 : constraints.maxWidth,
            );

            if (isSplitScreen) {
              // Tablet / Desktop: Katalog 65% di kiri + Panel Keranjang 35% sticky di kanan
              return Row(
                key: const Key('pos_tablet_split_layout'),
                children: [
                  Expanded(flex: 65, child: catalogBody),
                  Expanded(
                    flex: 35,
                    child: PosCartPanel(
                      isCreatingQris: _isCreatingQris,
                      onPayCash: _openCashCheckout,
                      onPayQris: _startQrisCheckout,
                    ),
                  ),
                ],
              );
            }

            // Smartphone: Grid menu 2 kolom + floating cart summary pill
            return Stack(
              children: [
                catalogBody,
                if (!cart.isEmpty)
                  Positioned(
                    left: AppSpacing.screenMargin,
                    right: AppSpacing.screenMargin,
                    bottom: AppSpacing.md,
                    child: PressableScale(
                      child: Material(
                        color: AppColors.primary,
                        elevation: 4,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        child: InkWell(
                          key: const Key('pos_floating_cart_pill'),
                          borderRadius: BorderRadius.circular(AppRadius.card),
                          onTap: _openMobileCartSheet,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondary,
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.full),
                                  ),
                                  child: Text(
                                    '${cart.totalItems} item',
                                    style: AppTypography.labelSm(
                                      color: AppColors.textOnPrimary,
                                    ).tabular,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.gutter),
                                Expanded(
                                  child: Text(
                                    FormatRupiah.format(cart.estimatedTotal),
                                    style: AppTypography.titleSm(
                                      color: AppColors.textOnPrimary,
                                    ).tabular,
                                  ),
                                ),
                                Text(
                                  'Keranjang',
                                  style: AppTypography.labelLg(
                                    color: AppColors.textOnPrimary,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  CupertinoIcons.chevron_up,
                                  size: 16,
                                  color: AppColors.textOnPrimary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildCatalogArea({
    required CatalogState catalogState,
    required PosCartState cart,
    required bool isSplitScreen,
    required double availableWidth,
  }) {
    final products = catalogState.filteredProducts;
    final crossAxisCount = availableWidth >= 780
        ? 4
        : availableWidth >= 560
            ? 3
            : 2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.sm,
            AppSpacing.screenMargin,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('pos_search_field'),
                controller: _searchController,
                onChanged: (v) => ref
                    .read(catalogControllerProvider.notifier)
                    .setSearchQuery(v),
                decoration: const InputDecoration(
                  fillColor: AppColors.surface,
                  hintText: 'Cari menu kopi / non-kopi...',
                  prefixIcon: Icon(
                    CupertinoIcons.search,
                    size: 19,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: ChoiceChip(
                        label: const Text('Semua'),
                        selected: catalogState.selectedCategoryId == null,
                        onSelected: (_) => ref
                            .read(catalogControllerProvider.notifier)
                            .setCategoryFilter(null),
                      ),
                    ),
                    for (final cat
                        in catalogState.categories.where((c) => c.isActive))
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: ChoiceChip(
                          label: Text(cat.name),
                          selected: catalogState.selectedCategoryId == cat.id,
                          onSelected: (_) => ref
                              .read(catalogControllerProvider.notifier)
                              .setCategoryFilter(cat.id),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: catalogState.isLoading && catalogState.products.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.screenMargin),
                  child: SkeletonListView(itemCount: 4),
                )
              : catalogState.errorMessage != null &&
                      catalogState.products.isEmpty
                  ? ErrorRetryView(
                      message: catalogState.errorMessage!,
                      onRetry: () => ref
                          .read(catalogControllerProvider.notifier)
                          .loadAll(),
                    )
                  : products.isEmpty
                      ? const EmptyState(
                          icon: CupertinoIcons.cube_box,
                          title: 'Menu Tidak Ditemukan',
                          subtitle:
                              'Ubah kata kunci pencarian atau pilih kategori lain.',
                        )
                      : GridView.builder(
                          padding: EdgeInsets.fromLTRB(
                            AppSpacing.screenMargin,
                            AppSpacing.xs,
                            AppSpacing.screenMargin,
                            (!isSplitScreen && !cart.isEmpty) ? 92 : AppSpacing.lg,
                          ),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: crossAxisCount,
                            crossAxisSpacing: AppSpacing.gutter,
                            mainAxisSpacing: AppSpacing.gutter,
                            childAspectRatio: 0.86,
                          ),
                          itemCount: products.length,
                          itemBuilder: (context, index) {
                            final product = products[index];
                            final qtyInCart = cart.quantityOf(product.id);
                            return StaggeredListItem(
                              index: index,
                              child: _PosProductTile(
                                product: product,
                                quantityInCart: qtyInCart,
                                onTap: () => ref
                                    .read(posCartControllerProvider.notifier)
                                    .addProduct(product),
                              ),
                            );
                          },
                        ),
        ),
      ],
    );
  }
}

class _PosProductTile extends StatelessWidget {
  const _PosProductTile({
    required this.product,
    required this.quantityInCart,
    required this.onTap,
  });

  final Product product;
  final int quantityInCart;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final canOrder = product.isActive && product.isAvailable;

    return PressableScale(
      enabled: canOrder,
      child: Card(
        key: Key('pos_product_card_${product.id}'),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
        onTap: canOrder ? onTap : null,
        child: Opacity(
          opacity: canOrder ? 1.0 : 0.55,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.secondarySurface,
                          borderRadius: BorderRadius.circular(AppRadius.input),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: product.localImageBytes != null
                            ? Image.memory(
                                product.localImageBytes!,
                                fit: BoxFit.cover,
                              )
                            : const Center(
                                child: CoffeeCupGlyph(size: 34),
                              ),
                      ),
                      if (quantityInCart > 0)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.full),
                            ),
                            child: Text(
                              '$quantityInCart',
                              key: Key('pos_product_badge_${product.id}'),
                              style: AppTypography.labelSm(
                                color: AppColors.textOnPrimary,
                              ).tabular,
                            ),
                          ),
                        ),
                      if (!canOrder)
                        Positioned(
                          top: 6,
                          left: 6,
                          child: StatusBadge(
                            label: !product.isActive ? 'Nonaktif' : 'Habis',
                            tone: StatusBadgeTone.error,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  product.name,
                  style: AppTypography.labelLg(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  product.categoryName,
                  style: AppTypography.labelSm(color: AppColors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  FormatRupiah.format(product.price),
                  style: AppTypography.titleSm(color: AppColors.primary).tabular,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }
}
