import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/constants/app_config.dart';
import '../../../../core/widgets/motion_widgets.dart';
import '../../../../core/widgets/roast_ledger_logo.dart';

class _OwnerDestination {
  const _OwnerDestination({
    required this.label,
    required this.route,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final String route;
  final IconData icon;
  final IconData activeIcon;
}

const _ownerDestinations = [
  _OwnerDestination(
    label: 'Beranda',
    route: AppRoutes.ownerDashboard,
    icon: CupertinoIcons.house,
    activeIcon: CupertinoIcons.house_fill,
  ),
  _OwnerDestination(
    label: 'Produk',
    route: AppRoutes.ownerProducts,
    icon: CupertinoIcons.cube_box,
    activeIcon: CupertinoIcons.cube_box_fill,
  ),
  _OwnerDestination(
    label: 'Stok',
    route: AppRoutes.ownerInventory,
    icon: CupertinoIcons.layers,
    activeIcon: CupertinoIcons.layers_fill,
  ),
  _OwnerDestination(
    label: 'Keuangan',
    route: AppRoutes.ownerFinance,
    icon: CupertinoIcons.chart_bar,
    activeIcon: CupertinoIcons.chart_bar_fill,
  ),
  _OwnerDestination(
    label: 'Lainnya',
    route: AppRoutes.ownerMore,
    icon: CupertinoIcons.square_grid_2x2,
    activeIcon: CupertinoIcons.square_grid_2x2_fill,
  ),
];

class OwnerShellScaffold extends StatelessWidget {
  const OwnerShellScaffold({
    super.key,
    required this.location,
    required this.child,
  });

  final String location;
  final Widget child;

  int get _selectedIndex {
    if (location.startsWith(AppRoutes.ownerProducts)) return 1;
    if (location.startsWith(AppRoutes.ownerInventory)) return 2;
    if (location.startsWith(AppRoutes.ownerFinance)) return 3;
    if (location.startsWith(AppRoutes.ownerMore) ||
        location.startsWith(AppRoutes.ownerWorkers) ||
        location.startsWith(AppRoutes.ownerSettings) ||
        location.startsWith(AppRoutes.ownerActivityLogs) ||
        location.startsWith(AppRoutes.ownerNotifications)) {
      return 4;
    }
    return 0;
  }

  void _onSelect(BuildContext context, int index) {
    final target = _ownerDestinations[index].route;
    if (target != location) {
      context.go(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isMobile = AppBreakpoints.isMobile(width);
        final isDesktop = AppBreakpoints.isDesktop(width);

        if (isMobile) {
          return Scaffold(
            body: child,
            bottomNavigationBar: Container(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(
                  top: BorderSide(color: AppColors.border, width: 1),
                ),
              ),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: 60,
                  child: Row(
                    children: [
                      for (int i = 0; i < _ownerDestinations.length; i++)
                        Expanded(
                          child: _IosNavTabItem(
                            key: Key('owner_nav_tab_$i'),
                            destination: _ownerDestinations[i],
                            selected: i == _selectedIndex,
                            onTap: () => _onSelect(context, i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        // Tablet (NavigationRail compact) & Desktop (NavigationRail extended)
        return Scaffold(
          body: Row(
            children: [
              NavigationRail(
                key: const Key('owner_navigation_rail'),
                extended: isDesktop,
                backgroundColor: AppColors.surface,
                selectedIndex: _selectedIndex,
                onDestinationSelected: (idx) => _onSelect(context, idx),
                indicatorColor: AppColors.secondarySurface,
                selectedIconTheme: const IconThemeData(
                  color: AppColors.primary,
                ),
                unselectedIconTheme: const IconThemeData(
                  color: AppColors.textSecondary,
                ),
                selectedLabelTextStyle: AppTypography.labelMd(
                  color: AppColors.primary,
                ),
                unselectedLabelTextStyle: AppTypography.labelMd(
                  color: AppColors.textSecondary,
                ),
                leading: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.md,
                    horizontal: AppSpacing.sm,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const RoastLedgerLogo(size: 38, showShadow: false),
                      if (isDesktop) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          AppConfig.appName,
                          style: AppTypography.brandWordmark(fontSize: 18),
                        ),
                      ],
                    ],
                  ),
                ),
                destinations: [
                  for (final item in _ownerDestinations)
                    NavigationRailDestination(
                      icon: Icon(item.icon),
                      selectedIcon: Icon(item.activeIcon),
                      label: Text(item.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1, thickness: 1),
              Expanded(child: child),
            ],
          ),
        );
      },
    );
  }
}

class _IosNavTabItem extends StatelessWidget {
  const _IosNavTabItem({
    super.key,
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _OwnerDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textSecondary;
    return PressableScale(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? destination.activeIcon : destination.icon,
              size: 22,
              color: color,
            ),
            const SizedBox(height: 3),
            Text(
              destination.label,
              style: AppTypography.labelSm(color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
