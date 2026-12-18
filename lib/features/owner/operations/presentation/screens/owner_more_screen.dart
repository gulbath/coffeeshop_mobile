import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/router.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/widgets/ios_content_frame.dart';
import '../../../../../core/widgets/status_badge.dart';
import '../providers/operations_controller.dart';

class OwnerMoreScreen extends ConsumerStatefulWidget {
  const OwnerMoreScreen({super.key});

  @override
  ConsumerState<OwnerMoreScreen> createState() => _OwnerMoreScreenState();
}

class _OwnerMoreScreenState extends ConsumerState<OwnerMoreScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(operationsControllerProvider.notifier).loadNotifications();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final opsState = ref.watch(operationsControllerProvider);
    final unread = opsState.unreadNotificationsCount;

    return Scaffold(
      appBar: AppBar(title: const Text('Menu Lainnya')),
      body: SafeArea(
        child: IosContentFrame(
          maxWidth: 720,
          child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          children: [
            Text(
              'TIM & OPERASIONAL',
              style: AppTypography.labelSm(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.sm),
            Card(
              child: Column(
                children: [
                  _MoreMenuTile(
                    key: const Key('more_menu_workers'),
                    icon: CupertinoIcons.person_2_fill,
                    iconBg: AppColors.secondarySurface,
                    iconColor: AppColors.primary,
                    title: 'Manajemen Worker',
                    subtitle: 'Kelola akun kasir, status aktif & nonaktif',
                    onTap: () => context.push(AppRoutes.ownerWorkers),
                  ),
                  const Divider(indent: 68),
                  _MoreMenuTile(
                    key: const Key('more_menu_settings'),
                    icon: CupertinoIcons.settings_solid,
                    iconBg: AppColors.infoSurface,
                    iconColor: AppColors.info,
                    title: 'Pengaturan Kedai',
                    subtitle: 'Nama kedai, struk, pajak & diskon opsional',
                    onTap: () => context.push(AppRoutes.ownerSettings),
                  ),
                  const Divider(indent: 68),
                  _MoreMenuTile(
                    key: const Key('more_menu_activity_logs'),
                    icon: CupertinoIcons.doc_plaintext,
                    iconBg: AppColors.warningSurface,
                    iconColor: AppColors.warning,
                    title: 'Activity Log (Audit)',
                    subtitle: 'Riwayat aktivitas Owner & Worker (read-only)',
                    onTap: () => context.push(AppRoutes.ownerActivityLogs),
                  ),
                  const Divider(indent: 68),
                  _MoreMenuTile(
                    key: const Key('more_menu_notifications'),
                    icon: CupertinoIcons.bell_fill,
                    iconBg: AppColors.errorSurface,
                    iconColor: AppColors.error,
                    title: 'Notifikasi',
                    subtitle: 'Peringatan stok minimum dan info sistem',
                    trailingBadge: unread > 0
                        ? StatusBadge(
                            label: '$unread baru',
                            tone: StatusBadgeTone.error,
                          )
                        : null,
                    onTap: () => context.push(AppRoutes.ownerNotifications),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'AKUN SAYA',
              style: AppTypography.labelSm(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.sm),
            Card(
              child: _MoreMenuTile(
                key: const Key('more_menu_profile'),
                icon: CupertinoIcons.person_crop_circle_fill,
                iconBg: AppColors.successSurface,
                iconColor: AppColors.success,
                title: 'Profil Akun',
                subtitle: 'Ubah nama, kata sandi, versi aplikasi & keluar',
                onTap: () => context.push(AppRoutes.profile),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class _MoreMenuTile extends StatelessWidget {
  const _MoreMenuTile({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailingBadge,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailingBadge;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: iconBg,
          borderRadius: BorderRadius.circular(AppRadius.input),
        ),
        child: Icon(icon, size: 20, color: iconColor),
      ),
      title: Text(title, style: AppTypography.titleSm()),
      subtitle: Text(subtitle, style: AppTypography.labelMd()),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingBadge != null) ...[
            trailingBadge!,
            const SizedBox(width: AppSpacing.sm),
          ],
          const Icon(
            CupertinoIcons.chevron_right,
            size: 16,
            color: AppColors.textSecondary,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}
