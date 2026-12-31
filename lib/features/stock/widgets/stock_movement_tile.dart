import 'package:material_ui/material_ui.dart';

import '../models/ingredient_model.dart';
import '../models/stock_movement_model.dart';
import 'inventory_design_tokens.dart';

/// Kartu item riwayat mutasi stok untuk tab `Riwayat Mutasi` pada `StockScreen`.
class StockMovementTile extends StatelessWidget {
  const StockMovementTile({
    super.key,
    required this.movement,
    this.ingredient,
  });

  final StockMovementModel movement;
  final IngredientModel? ingredient;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color bgColor, Color fgColor, String qtyLabel) =
        switch (movement.type) {
      StockMovementType.stockIn => (
          Icons.south_west_rounded,
          InventoryColors.safeBg,
          InventoryColors.safeText,
          '+${_formatQty(movement.qty)}',
        ),
      StockMovementType.stockOut => (
          Icons.north_east_rounded,
          InventoryColors.criticalBg,
          InventoryColors.criticalText,
          '-${_formatQty(movement.qty.abs())}',
        ),
      StockMovementType.adjustment => (
          Icons.tune_rounded,
          InventoryColors.warningBg,
          InventoryColors.warningText,
          movement.qty >= 0
              ? '+${_formatQty(movement.qty)}'
              : '-${_formatQty(movement.qty.abs())}',
        ),
    };

    return Container(
      decoration: BoxDecoration(
        color: InventoryColors.cardSurface,
        borderRadius: BorderRadius.circular(InventoryRadii.card),
        border: Border.all(color: InventoryColors.cardBorder, width: 1),
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: fgColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        ingredient?.name ?? 'Bahan #${movement.ingredientId}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: InventoryTextStyles.text(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: InventoryColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      qtyLabel,
                      style: InventoryTextStyles.numericPrimary(
                        fontSize: 14,
                        color: fgColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  movement.note,
                  style: InventoryTextStyles.text(
                    fontSize: 13,
                    color: InventoryColors.textSecondary,
                    height: 18 / 13,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        movement.type.label,
                        style: InventoryTextStyles.text(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: fgColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      InventoryFormatters.shortDateTime(movement.createdAt),
                      style: InventoryTextStyles.numericSecondary(
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatQty(double value) {
    final formatted = InventoryFormatters.number(value);
    final unit = ingredient?.unit.label;
    return unit == null ? formatted : '$formatted $unit';
  }
}
