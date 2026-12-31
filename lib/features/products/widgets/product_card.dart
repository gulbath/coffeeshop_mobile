import 'package:material_ui/material_ui.dart';

import '../../stock/widgets/inventory_design_tokens.dart';
import '../models/product_model.dart';
import 'ios_toggle_switch.dart';

/// Kartu produk katalog menu sesuai desain Figma `Produk & Kategori` (`3:1132`).
///
/// Menampilkan thumbnail 80x80, nama produk, badge `Tersedia`/`Nonaktif`,
/// kategori & jumlah bahan resep, harga jual, pill `HPP Rp ... • XX%`,
/// aksi cepat (`Resep`, `Ubah`, `Nonaktifkan`/`Aktifkan`, `Hapus`), dan iOS Switch.
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.categoryName,
    required this.recipeItemCount,
    required this.onRecipeTap,
    required this.onEditTap,
    required this.onToggleActive,
    required this.onDeleteTap,
  });

  final ProductModel product;
  final String categoryName;
  final int recipeItemCount;
  final VoidCallback onRecipeTap;
  final VoidCallback onEditTap;
  final VoidCallback onToggleActive;
  final VoidCallback onDeleteTap;

  @override
  Widget build(BuildContext context) {
    final hasHpp = product.hpp > 0;
    final marginPct = product.marginPercentage.round();
    final isLoss = hasHpp && product.grossMargin < 0;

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
          // Bagian Atas: Thumbnail + Info Produk
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _ProductThumbnail(imageUrl: product.imageUrl),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // Baris 1: Nama Produk + Badge Status
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            product.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: InventoryTextStyles.cardTitle(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _ProductStatusBadge(isActive: product.isActive),
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Baris 2: Kategori & Info Resep
                    Text(
                      recipeItemCount > 0
                          ? '$categoryName • $recipeItemCount bahan'
                          : categoryName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: InventoryTextStyles.numericSecondary(),
                    ),
                    const SizedBox(height: 8),

                    // Baris 3: Harga Jual + Pill HPP & Margin
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          InventoryFormatters.rupiah(product.price),
                          style: InventoryTextStyles.numericPrimary(),
                        ),
                        if (hasHpp)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isLoss
                                  ? InventoryColors.criticalBg
                                  : InventoryColors.warmBeige,
                              borderRadius:
                                  BorderRadius.circular(InventoryRadii.pill),
                            ),
                            child: Text(
                              'HPP ${InventoryFormatters.rupiah(product.hpp)} • $marginPct%',
                              style: InventoryTextStyles.badge(
                                color: isLoss
                                    ? InventoryColors.criticalText
                                    : InventoryColors.warmIconBrown,
                              ).copyWith(fontWeight: FontWeight.w500),
                            ),
                          ),
                      ],
                    ),
                  ],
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
          const SizedBox(height: 12),

          // Bagian Bawah: Aksi Kiri (Resep, Ubah, Nonaktifkan, Hapus) + Switch Kanan
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        _InlineAction(
                          icon: Icons.receipt_long_outlined,
                          label: 'Resep',
                          color: InventoryColors.iosBlue,
                          onTap: onRecipeTap,
                        ),
                        _InlineAction(
                          icon: Icons.edit_outlined,
                          label: 'Ubah',
                          color: InventoryColors.iosBlue,
                          onTap: onEditTap,
                        ),
                        _InlineAction(
                          label: product.isActive ? 'Nonaktifkan' : 'Aktifkan',
                          color: product.isActive
                              ? InventoryColors.warningText
                              : InventoryColors.safeText,
                          onTap: onToggleActive,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _InlineAction(
                      icon: Icons.delete_outline_rounded,
                      label: 'Hapus',
                      color: const Color(0xFFC91D14),
                      onTap: onDeleteTap,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IosToggleSwitch(
                value: product.isActive,
                onChanged: (_) => onToggleActive(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProductThumbnail extends StatelessWidget {
  const _ProductThumbnail({this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;

    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        color: InventoryColors.warmBeige,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: InventoryColors.warmBeigeBorder, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasImage
          ? Image.network(
              imageUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const _CoffeePlaceholderIcon(),
            )
          : const _CoffeePlaceholderIcon(),
    );
  }
}

class _CoffeePlaceholderIcon extends StatelessWidget {
  const _CoffeePlaceholderIcon();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(
        Icons.coffee_outlined,
        size: 30,
        color: InventoryColors.warmIconBrown,
      ),
    );
  }
}

class _ProductStatusBadge extends StatelessWidget {
  const _ProductStatusBadge({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isActive ? InventoryColors.safeBg : InventoryColors.warmBeige,
        borderRadius: BorderRadius.circular(InventoryRadii.pill),
      ),
      child: Text(
        isActive ? 'Tersedia' : 'Nonaktif',
        style: InventoryTextStyles.badge(
          color: isActive
              ? InventoryColors.safeText
              : InventoryColors.textSecondary,
        ).copyWith(fontWeight: FontWeight.w500),
      ),
    );
  }
}

class _InlineAction extends StatelessWidget {
  const _InlineAction({
    this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData? icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: InventoryTextStyles.text(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
                height: 18 / 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
