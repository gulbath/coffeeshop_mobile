import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/ingredient_model.dart';
import '../providers/stock_providers.dart';
import '../widgets/ingredient_card.dart';
import '../widgets/ingredient_form_sheet.dart';
import '../widgets/inventory_design_tokens.dart';
import '../widgets/stock_movement_tile.dart';
import '../widgets/stock_update_sheet.dart';

enum _StockMainTab { ingredients, movements }

/// Layar utama modul Stok & Bahan Baku (Fase 4 — LIMA Coffee).
///
/// Mengikuti desain Figma `Stok & Bahan Baku` (iOS 18 Minimalis & Clean):
/// - Top bar terpusat `Stok & Bahan Baku` + tombol `+ Bahan`
/// - Segmented Control `Bahan Baku (N)` | `Riwayat Mutasi`
/// - Bar pencarian + filter pill `Kritis (N)`
/// - Daftar kartu bahan baku dengan aksi `Restock`, `Sesuaikan`, dan `Ubah`
class StockScreen extends ConsumerStatefulWidget {
  const StockScreen({super.key});

  @override
  ConsumerState<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends ConsumerState<StockScreen> {
  _StockMainTab _activeTab = _StockMainTab.ingredients;
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(stockSearchQueryProvider),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stockAsync = ref.watch(stockProvider);
    final totalCount = stockAsync.asData?.value.length ?? 0;
    final criticalCount = ref.watch(lowStockCountProvider);
    final activeFilter = ref.watch(stockFilterProvider);
    final isCriticalOnly = activeFilter == StockFilterOption.critical;

    return Scaffold(
      backgroundColor: InventoryColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            // Top Navigation Bar (sesuai Figma Header 48px)
            _StockTopBar(
              onAddTap: () => showIngredientFormSheet(context),
            ),

            // Segmented Control: Bahan Baku (N) | Riwayat Mutasi
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: _StockSegmentedControl(
                activeTab: _activeTab,
                ingredientCount: totalCount,
                onChanged: (tab) => setState(() => _activeTab = tab),
              ),
            ),

            // Search Bar + Kritis Filter Pill (hanya pada tab Bahan Baku)
            if (_activeTab == _StockMainTab.ingredients) ...<Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: _StockSearchField(
                        controller: _searchController,
                        onChanged: (value) {
                          ref
                              .read(stockSearchQueryProvider.notifier)
                              .setQuery(value);
                          setState(() {});
                        },
                        onClear: () {
                          _searchController.clear();
                          ref.read(stockSearchQueryProvider.notifier).clear();
                          setState(() {});
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    _CriticalFilterPill(
                      count: criticalCount,
                      isActive: isCriticalOnly,
                      onTap: () {
                        ref.read(stockFilterProvider.notifier).setFilter(
                              isCriticalOnly
                                  ? StockFilterOption.all
                                  : StockFilterOption.critical,
                            );
                      },
                    ),
                  ],
                ),
              ),
            ],

            // Konten Utama
            Expanded(
              child: _activeTab == _StockMainTab.ingredients
                  ? _IngredientsListBody(
                      stockAsync: stockAsync,
                      onResetFilters: () {
                        _searchController.clear();
                        ref.read(stockSearchQueryProvider.notifier).clear();
                        ref
                            .read(stockFilterProvider.notifier)
                            .setFilter(StockFilterOption.all);
                      },
                    )
                  : const _MovementsListBody(),
            ),
          ],
        ),
      ),
    );
  }
}

class _StockTopBar extends StatelessWidget {
  const _StockTopBar({required this.onAddTap});

  final VoidCallback onAddTap;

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
                'Stok & Bahan Baku',
                style: InventoryTextStyles.navTitle(),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onAddTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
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
                        'Bahan',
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

class _StockSegmentedControl extends StatelessWidget {
  const _StockSegmentedControl({
    required this.activeTab,
    required this.ingredientCount,
    required this.onChanged,
  });

  final _StockMainTab activeTab;
  final int ingredientCount;
  final ValueChanged<_StockMainTab> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: InventoryColors.warmBeige,
        borderRadius: BorderRadius.circular(InventoryRadii.segmentContainer),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SegmentTabItem(
              label: 'Bahan Baku ($ingredientCount)',
              isActive: activeTab == _StockMainTab.ingredients,
              onTap: () => onChanged(_StockMainTab.ingredients),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentTabItem(
              label: 'Riwayat Mutasi',
              isActive: activeTab == _StockMainTab.movements,
              onTap: () => onChanged(_StockMainTab.movements),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentTabItem extends StatelessWidget {
  const _SegmentTabItem({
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
          borderRadius: BorderRadius.circular(InventoryRadii.segmentThumb),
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
                ? InventoryColors.primaryEspresso
                : InventoryColors.textSecondary,
            height: 18 / 13,
            tabular: true,
          ),
        ),
      ),
    );
  }
}

class _StockSearchField extends StatelessWidget {
  const _StockSearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: InventoryColors.cardSurface,
        borderRadius: BorderRadius.circular(InventoryRadii.input),
        border: Border.all(color: InventoryColors.inputBorder, width: 1),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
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
              controller: controller,
              onChanged: onChanged,
              style: InventoryTextStyles.text(
                fontSize: 15,
                color: InventoryColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'Cari bahan baku...',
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
          if (controller.text.isNotEmpty)
            GestureDetector(
              onTap: onClear,
              child: const Icon(
                Icons.cancel_rounded,
                size: 17,
                color: InventoryColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}

class _CriticalFilterPill extends StatelessWidget {
  const _CriticalFilterPill({
    required this.count,
    required this.isActive,
    required this.onTap,
  });

  final int count;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: isActive
              ? InventoryColors.warningBg
              : InventoryColors.warmBeige,
          borderRadius: BorderRadius.circular(InventoryRadii.pill),
          border: Border.all(
            color: isActive
                ? InventoryColors.warningText
                : InventoryColors.warmBeigeBorder,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.warning_amber_rounded,
              size: 18,
              color: InventoryColors.warningText,
            ),
            const SizedBox(width: 5),
            Text(
              'Kritis ($count)',
              style: InventoryTextStyles.text(
                fontSize: 13,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                color: isActive
                    ? InventoryColors.warningText
                    : InventoryColors.textPrimary,
                height: 18 / 13,
                tabular: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IngredientsListBody extends ConsumerWidget {
  const _IngredientsListBody({
    required this.stockAsync,
    required this.onResetFilters,
  });

  final AsyncValue<List<IngredientModel>> stockAsync;
  final VoidCallback onResetFilters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return stockAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator.adaptive(),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Gagal memuat data stok: $err',
            textAlign: TextAlign.center,
            style: InventoryTextStyles.text(
              color: InventoryColors.criticalText,
            ),
          ),
        ),
      ),
      data: (_) {
        final filtered = ref.watch(filteredIngredientsProvider);
        final hasActiveFilter =
            ref.watch(stockSearchQueryProvider).trim().isNotEmpty ||
                ref.watch(stockFilterProvider) != StockFilterOption.all;

        if (filtered.isEmpty) {
          return _EmptyStateView(
            icon: Icons.inventory_2_outlined,
            title: hasActiveFilter
                ? 'Bahan Tidak Ditemukan'
                : 'Belum Ada Bahan Baku',
            subtitle: hasActiveFilter
                ? 'Tidak ada bahan baku yang cocok dengan pencarian atau filter aktif.'
                : 'Tambahkan bahan baku pertama untuk mulai memantau stok dan HPP.',
            actionLabel: hasActiveFilter ? 'Reset Filter' : 'Tambah Bahan',
            onAction: hasActiveFilter
                ? onResetFilters
                : () => showIngredientFormSheet(context),
          );
        }

        return RefreshIndicator(
          color: InventoryColors.primaryEspresso,
          onRefresh: () => ref.read(stockProvider.notifier).refresh(),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            itemCount: filtered.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final ingredient = filtered[index];
              return IngredientCard(
                ingredient: ingredient,
                onRestock: () => showStockUpdateSheet(
                  context,
                  ingredient: ingredient,
                  initialMode: StockUpdateMode.restock,
                ),
                onAdjust: () => showStockUpdateSheet(
                  context,
                  ingredient: ingredient,
                  initialMode: StockUpdateMode.opname,
                ),
                onEdit: () => showIngredientFormSheet(
                  context,
                  existingIngredient: ingredient,
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _MovementsListBody extends ConsumerWidget {
  const _MovementsListBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movementsAsync = ref.watch(stockMovementsProvider);
    final ingredientMap = ref.watch(ingredientMapProvider);

    return movementsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator.adaptive(),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Gagal memuat riwayat mutasi: $err',
            textAlign: TextAlign.center,
            style: InventoryTextStyles.text(
              color: InventoryColors.criticalText,
            ),
          ),
        ),
      ),
      data: (movements) {
        if (movements.isEmpty) {
          return const _EmptyStateView(
            icon: Icons.history_rounded,
            title: 'Belum Ada Riwayat Mutasi',
            subtitle:
                'Aktivitas stok masuk, pemakaian POS, dan penyesuaian opname akan tercatat di sini.',
          );
        }

        return RefreshIndicator(
          color: InventoryColors.primaryEspresso,
          onRefresh: () => ref.read(stockMovementsProvider.notifier).refresh(),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            itemCount: movements.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final movement = movements[index];
              return StockMovementTile(
                movement: movement,
                ingredient: ingredientMap[movement.ingredientId],
              );
            },
          ),
        );
      },
    );
  }
}

class _EmptyStateView extends StatelessWidget {
  const _EmptyStateView({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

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
                color: InventoryColors.textPrimary,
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
            if (actionLabel != null && onAction != null) ...<Widget>[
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
                  actionLabel!,
                  style: InventoryTextStyles.text(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
