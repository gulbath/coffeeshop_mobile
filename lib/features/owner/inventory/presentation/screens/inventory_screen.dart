import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/utils/format_rupiah.dart';
import '../../../../../core/widgets/empty_state.dart';
import '../../../../../core/widgets/error_retry_view.dart';
import '../../../../../core/widgets/ios_content_frame.dart';
import '../../../../../core/widgets/loading_skeleton.dart';
import '../../../../../core/widgets/motion_widgets.dart';
import '../../../../../core/widgets/status_badge.dart';
import '../../domain/entities/inventory_entities.dart';
import '../providers/inventory_controller.dart';
import '../widgets/ingredient_sheets.dart';

enum _InventorySegment { ingredients, movements }

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  _InventorySegment _segment = _InventorySegment.ingredients;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(inventoryControllerProvider.notifier).loadAll();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(inventoryControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stok & Bahan Baku'),
        actions: [
          if (_segment == _InventorySegment.ingredients)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: TextButton.icon(
                key: const Key('inventory_add_ingredient_button'),
                onPressed: () async {
                  final saved = await showIngredientFormSheet(context);
                  if (saved == true && mounted) {
                    _showSnack('Bahan baku berhasil ditambahkan.');
                  }
                },
                icon: const Icon(CupertinoIcons.add_circled, size: 18),
                label: const Text('Bahan'),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: IosContentFrame(
          child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () =>
              ref.read(inventoryControllerProvider.notifier).loadAll(),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            children: [
              CupertinoSlidingSegmentedControl<_InventorySegment>(
                key: const Key('inventory_segment_control'),
                groupValue: _segment,
                backgroundColor: AppColors.secondarySurface,
                thumbColor: AppColors.surface,
                onValueChanged: (val) {
                  if (val != null) setState(() => _segment = val);
                },
                children: {
                  _InventorySegment.ingredients: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Bahan Baku (${state.ingredients.length})',
                      style: AppTypography.labelMd(
                        color: _segment == _InventorySegment.ingredients
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                  _InventorySegment.movements: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Riwayat Mutasi',
                      style: AppTypography.labelMd(
                        color: _segment == _InventorySegment.movements
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                },
              ),
              const SizedBox(height: AppSpacing.md),

              if (state.isLoading && state.ingredients.isEmpty)
                const SkeletonListView(itemCount: 4, itemHeight: 92)
              else if (state.errorMessage != null && state.ingredients.isEmpty)
                ErrorRetryView(
                  message: state.errorMessage!,
                  onRetry: () =>
                      ref.read(inventoryControllerProvider.notifier).loadAll(),
                )
              else if (_segment == _InventorySegment.ingredients)
                _buildIngredientsTab(state)
              else
                _buildMovementsTab(state),
            ],
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildIngredientsTab(InventoryState state) {
    final items = state.filteredIngredients;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('inventory_search_field'),
                controller: _searchController,
                onChanged: (v) => ref
                    .read(inventoryControllerProvider.notifier)
                    .setSearchQuery(v),
                decoration: const InputDecoration(
                  fillColor: AppColors.surface,
                  hintText: 'Cari bahan baku...',
                  prefixIcon: Icon(
                    CupertinoIcons.search,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            FilterChip(
              key: const Key('inventory_low_stock_filter'),
              label: Text('Kritis (${state.lowStockCount})'),
              selected: state.onlyLowStock,
              onSelected: (v) => ref
                  .read(inventoryControllerProvider.notifier)
                  .toggleOnlyLowStock(v),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (items.isEmpty)
          const EmptyState(
            icon: CupertinoIcons.layers,
            title: 'Bahan Baku Kosong',
            subtitle:
                'Tambahkan bahan baku seperti biji kopi, susu, dan cup untuk mulai melacak stok otomatis.',
          )
        else
          for (int i = 0; i < items.length; i++) ...[
            StaggeredListItem(
              index: i,
              child: _IngredientCard(
                ingredient: items[i],
                onRestock: () async {
                  final saved =
                      await showRestockSheet(context, ingredient: items[i]);
                  if (saved == true && mounted) {
                    _showSnack('Restock ${items[i].name} berhasil dicatat.');
                  }
                },
                onAdjust: () async {
                  final saved = await showStockAdjustmentSheet(
                    context,
                    ingredient: items[i],
                  );
                  if (saved == true && mounted) {
                    _showSnack('Penyesuaian stok ${items[i].name} disimpan.');
                  }
                },
                onEdit: () async {
                  final saved = await showIngredientFormSheet(
                    context,
                    ingredient: items[i],
                  );
                  if (saved == true && mounted) {
                    _showSnack('Bahan baku ${items[i].name} diperbarui.');
                  }
                },
              ),
            ),
            const SizedBox(height: AppSpacing.gutter),
          ],
      ],
    );
  }

  Widget _buildMovementsTab(InventoryState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: ChoiceChip(
                  label: const Text('Semua'),
                  selected: state.movementTypeFilter == null,
                  onSelected: (_) => ref
                      .read(inventoryControllerProvider.notifier)
                      .setMovementTypeFilter(null),
                ),
              ),
              for (final type in StockMovementType.values)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    label: Text(type.label),
                    selected: state.movementTypeFilter == type,
                    onSelected: (_) => ref
                        .read(inventoryControllerProvider.notifier)
                        .setMovementTypeFilter(type),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            ChoiceChip(
              label: const Text('Semua Tanggal'),
              selected: state.movementDaysRange == null,
              onSelected: (_) => ref
                  .read(inventoryControllerProvider.notifier)
                  .setMovementDaysRange(null),
            ),
            ChoiceChip(
              label: const Text('7 Hari'),
              selected: state.movementDaysRange == 7,
              onSelected: (_) => ref
                  .read(inventoryControllerProvider.notifier)
                  .setMovementDaysRange(7),
            ),
            ChoiceChip(
              label: const Text('30 Hari'),
              selected: state.movementDaysRange == 30,
              onSelected: (_) => ref
                  .read(inventoryControllerProvider.notifier)
                  .setMovementDaysRange(30),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (state.movements.isEmpty)
          const EmptyState(
            icon: CupertinoIcons.clock,
            title: 'Belum Ada Mutasi Stok',
            subtitle:
                'Riwayat restock, penjualan POS, dan penyesuaian stok akan tercatat di sini.',
          )
        else
          for (int i = 0; i < state.movements.length; i++) ...[
            StaggeredListItem(
              index: i,
              child: _MovementCard(movement: state.movements[i]),
            ),
            const SizedBox(height: AppSpacing.gutter),
          ],
      ],
    );
  }
}

class _IngredientCard extends StatelessWidget {
  const _IngredientCard({
    required this.ingredient,
    required this.onRestock,
    required this.onAdjust,
    required this.onEdit,
  });

  final Ingredient ingredient;
  final VoidCallback onRestock;
  final VoidCallback onAdjust;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final isLow = ingredient.isLowStock;

    return Card(
      key: Key('ingredient_card_${ingredient.id}'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    ingredient.name,
                    style: AppTypography.titleSm(),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                StatusBadge(
                  label: isLow ? 'Stok Kritis' : 'Stok Aman',
                  tone: isLow ? StatusBadgeTone.error : StatusBadgeTone.success,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: 4,
              children: [
                Text(
                  'Stok: ${FormatRupiah.formatQuantity(ingredient.currentStock, ingredient.unit.label)}',
                  style: AppTypography.labelLg(
                    color: isLow ? AppColors.error : AppColors.primary,
                  ).tabular,
                ),
                Text(
                  'Min: ${FormatRupiah.formatQuantity(ingredient.minStock, ingredient.unit.label)}',
                  style: AppTypography.labelMd().tabular,
                ),
                Text(
                  'Biaya: ${FormatRupiah.format(ingredient.costPerUnit)}/${ingredient.unit.label}',
                  style: AppTypography.labelMd().tabular,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.gutter),
            const Divider(),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  key: Key('ingredient_restock_button_${ingredient.id}'),
                  onPressed: onRestock,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.success,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(CupertinoIcons.plus_circle, size: 16),
                  label: const Text('Restock'),
                ),
                TextButton.icon(
                  key: Key('ingredient_adjust_button_${ingredient.id}'),
                  onPressed: onAdjust,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.warning,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(CupertinoIcons.slider_horizontal_3, size: 16),
                  label: const Text('Sesuaikan'),
                ),
                TextButton.icon(
                  key: Key('ingredient_edit_button_${ingredient.id}'),
                  onPressed: onEdit,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(CupertinoIcons.pencil, size: 16),
                  label: const Text('Ubah'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MovementCard extends StatelessWidget {
  const _MovementCard({required this.movement});

  final StockMovement movement;

  @override
  Widget build(BuildContext context) {
    final isPositive = movement.quantityChange >= 0;
    final tone = switch (movement.type) {
      StockMovementType.stockIn => StatusBadgeTone.success,
      StockMovementType.sale => StatusBadgeTone.info,
      StockMovementType.adjustment => StatusBadgeTone.warning,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    movement.ingredientName,
                    style: AppTypography.titleSm(),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                StatusBadge(label: movement.type.label, tone: tone),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  '${isPositive ? '+' : ''}${FormatRupiah.formatQuantity(movement.quantityChange, movement.unit.label)}',
                  style: AppTypography.labelLg(
                    color: isPositive ? AppColors.success : AppColors.error,
                  ).tabular,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '(${FormatRupiah.formatQuantity(movement.stockBefore)} → ${FormatRupiah.formatQuantity(movement.stockAfter, movement.unit.label)})',
                    style: AppTypography.labelMd().tabular,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            if (movement.reason != null) ...[
              const SizedBox(height: 4),
              Text(
                movement.reason!,
                style: AppTypography.bodyMd(color: AppColors.textPrimary),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              '${movement.actorName ?? 'Sistem'} • ${FormatRupiah.formatDateTime(movement.createdAt)}',
              style: AppTypography.labelSm(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
