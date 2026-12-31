import 'package:material_ui/material_ui.dart';

import '../../stock/widgets/inventory_design_tokens.dart';
import '../models/category_model.dart';

/// Kartu kategori menu sesuai desain Figma `Produk & Kategori — Tab Kategori` (`4:1260`).
///
/// Menampilkan nama kategori, badge `Aktif`/`Nonaktif` (bisa diketuk untuk toggle cepat),
/// jumlah produk terhubung, serta tombol ikon edit pensil biru.
class CategoryCard extends StatelessWidget {
  const CategoryCard({
    super.key,
    required this.category,
    required this.productCount,
    required this.onEditTap,
    required this.onToggleActive,
  });

  final CategoryModel category;
  final int productCount;
  final VoidCallback onEditTap;
  final VoidCallback onToggleActive;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onEditTap,
      borderRadius: BorderRadius.circular(InventoryRadii.card),
      child: Container(
        decoration: BoxDecoration(
          color: InventoryColors.cardSurface,
          borderRadius: BorderRadius.circular(InventoryRadii.card),
          border: Border.all(color: InventoryColors.cardBorder, width: 1),
        ),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          category.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: InventoryTextStyles.cardTitle(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: onToggleActive,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: category.isActive
                                ? InventoryColors.safeBg
                                : InventoryColors.warmBeige,
                            borderRadius:
                                BorderRadius.circular(InventoryRadii.pill),
                          ),
                          child: Text(
                            category.isActive ? 'Aktif' : 'Nonaktif',
                            style: InventoryTextStyles.badge(
                              color: category.isActive
                                  ? InventoryColors.safeText
                                  : InventoryColors.textSecondary,
                            ).copyWith(fontWeight: FontWeight.w500),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$productCount produk',
                    style: InventoryTextStyles.numericSecondary(),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 20),
            IconButton(
              onPressed: onEditTap,
              tooltip: 'Ubah kategori ${category.name}',
              padding: const EdgeInsets.all(6),
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: const Icon(
                Icons.edit_outlined,
                size: 20,
                color: InventoryColors.iosBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
