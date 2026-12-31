import 'package:material_ui/material_ui.dart';

import '../models/ingredient_model.dart';
import 'inventory_design_tokens.dart';

/// Kartu bahan baku sesuai desain Figma `Stok & Bahan Baku` (LIMA Coffee).
///
/// Menampilkan nama bahan, badge status stok (`Stok Aman`, `Stok Menipis`, `Stok Habis`),
/// jumlah stok saat ini vs minimum, harga pokok per satuan, serta 3 aksi cepat:
/// `Restock`, `Sesuaikan`, dan `Ubah`.
class IngredientCard extends StatelessWidget {
  const IngredientCard({
    super.key,
    required this.ingredient,
    required this.onRestock,
    required this.onAdjust,
    required this.onEdit,
  });

  final IngredientModel ingredient;
  final VoidCallback onRestock;
  final VoidCallback onAdjust;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final status = ingredient.status;

    return Container(
      decoration: BoxDecoration(
        color: InventoryColors.cardSurface,
        borderRadius: BorderRadius.circular(InventoryRadii.card),
        border: Border.all(color: InventoryColors.cardBorder, width: 1),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Baris 1: Nama Bahan & Badge Status Stok
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  ingredient.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: InventoryTextStyles.cardTitle(),
                ),
              ),
              const SizedBox(width: 8),
              StockStatusBadge(status: status),
            ],
          ),
          const SizedBox(height: 12),

          // Baris 2: Jumlah Stok Saat Ini & Stok Minimum
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                InventoryFormatters.quantity(
                  ingredient.currentStock,
                  ingredient.unit,
                ),
                style: InventoryTextStyles.numericPrimary(
                  color: status == StockStatus.outOfStock
                      ? InventoryColors.criticalText
                      : InventoryColors.textPrimary,
                ),
              ),
              Text(
                'Min: ${InventoryFormatters.quantity(ingredient.minStock, ingredient.unit)}',
                style: InventoryTextStyles.numericSecondary(),
              ),
            ],
          ),
          const SizedBox(height: 4),

          // Baris 3: Harga Pokok per Satuan
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                'Harga Pokok',
                style: InventoryTextStyles.text(
                  fontSize: 13,
                  color: InventoryColors.textSecondary,
                  height: 18 / 13,
                ),
              ),
              Text(
                InventoryFormatters.costPerUnit(
                  ingredient.costPerUnit,
                  ingredient.unit,
                ),
                style: InventoryTextStyles.numericSecondary(
                  fontWeight: FontWeight.w500,
                  color: InventoryColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Hairline Divider
          const Divider(
            height: 1,
            thickness: 1,
            color: InventoryColors.hairlineDivider,
          ),
          const SizedBox(height: 10),

          // Baris 4: 3 Aksi Cepat (Restock, Sesuaikan, Ubah)
          Row(
            children: <Widget>[
              Expanded(
                child: _CardActionButton(
                  icon: Icons.add_circle_outline_rounded,
                  label: 'Restock',
                  color: InventoryColors.safeText,
                  onTap: onRestock,
                ),
              ),
              Expanded(
                child: _CardActionButton(
                  icon: Icons.tune_rounded,
                  label: 'Sesuaikan',
                  color: InventoryColors.warningText,
                  onTap: onAdjust,
                ),
              ),
              Expanded(
                child: _CardActionButton(
                  icon: Icons.edit_outlined,
                  label: 'Ubah',
                  color: InventoryColors.iosBlue,
                  onTap: onEdit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Pill badge status ketersediaan stok (`Stok Aman`, `Stok Menipis`, `Stok Habis`).
class StockStatusBadge extends StatelessWidget {
  const StockStatusBadge({super.key, required this.status});

  final StockStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: status.badgeBg,
        borderRadius: BorderRadius.circular(InventoryRadii.pill),
      ),
      child: Text(
        status.badgeLabel,
        style: InventoryTextStyles.badge(color: status.badgeText),
      ),
    );
  }
}

class _CardActionButton extends StatelessWidget {
  const _CardActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: InventoryTextStyles.text(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: color,
                  height: 18 / 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
