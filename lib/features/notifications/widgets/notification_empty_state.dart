import 'package:material_ui/material_ui.dart';

import '../../stock/widgets/inventory_design_tokens.dart';

/// Empty State layar Notifikasi persis sesuai desain Figma `Notifikasi` (`6:1858`).
///
/// Menampilkan kotak membulat beige `#EFECE9` (64x64, radius 16) dengan ikon
/// lonceng dicoret `#7D4825` (28px), judul `Tidak Ada Notifikasi`, dan deskripsi.
class NotificationEmptyState extends StatelessWidget {
  const NotificationEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: InventoryColors.warmBeige,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Center(
                child: Icon(
                  Icons.notifications_off_outlined,
                  size: 28,
                  color: InventoryColors.warmIconBrown,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Tidak Ada Notifikasi',
              textAlign: TextAlign.center,
              style: InventoryTextStyles.text(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: InventoryColors.textPrimary,
                height: 24 / 18,
              ),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 310),
              child: Text(
                'Peringatan stok menipis dan pemberitahuan\npenting kedai akan muncul di sini.',
                textAlign: TextAlign.center,
                style: InventoryTextStyles.text(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: InventoryColors.textSecondary,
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
