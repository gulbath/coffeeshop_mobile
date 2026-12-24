import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/domain/entities/user_role.dart';
import '../features/auth/presentation/providers/auth_controller.dart';
import '../features/auth/presentation/providers/auth_state.dart';
import '../features/auth/presentation/providers/splash_gate_provider.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/splash_screen.dart';
import '../features/owner/catalog/presentation/screens/catalog_screen.dart';
import '../features/owner/dashboard/presentation/screens/owner_home_screen.dart';
import '../features/owner/finance/presentation/screens/finance_screen.dart';
import '../features/owner/inventory/presentation/screens/inventory_screen.dart';
import '../features/owner/inventory/presentation/screens/product_recipe_screen.dart';
import '../features/owner/operations/presentation/screens/activity_logs_screen.dart';
import '../features/owner/operations/presentation/screens/notifications_screen.dart';
import '../features/owner/operations/presentation/screens/owner_more_screen.dart';
import '../features/owner/operations/presentation/screens/shop_settings_screen.dart';
import '../features/owner/shell/presentation/owner_shell_scaffold.dart';
import '../features/owner/workers/presentation/screens/worker_management_screen.dart';
import '../features/pos/domain/entities/pos_entities.dart';
import '../features/pos/presentation/screens/cash_payment_screen.dart';
import '../features/pos/presentation/screens/pos_screen.dart';
import '../features/pos/presentation/screens/qris_payment_screen.dart';
import '../features/pos/presentation/screens/receipt_screen.dart';
import '../features/pos/presentation/screens/transaction_history_screen.dart';
import '../features/profile/presentation/screens/profile_screen.dart';
import '../features/worker/dashboard/presentation/screens/worker_home_screen.dart';
import '../features/worker/shell/presentation/worker_shell_scaffold.dart';
import 'theme/app_motion.dart';

class AppRoutes {
  const AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';

  // Owner routes (semua terproteksi RBAC karena berawalan /owner)
  static const String ownerDashboard = '/owner';
  static const String ownerProducts = '/owner/products';
  static const String ownerProductRecipe = '/owner/products/:id/recipe';
  static const String ownerInventory = '/owner/inventory';
  static const String ownerFinance = '/owner/finance';
  static const String ownerMore = '/owner/more';
  static const String ownerWorkers = '/owner/workers';
  static const String ownerSettings = '/owner/settings';
  static const String ownerActivityLogs = '/owner/activity-logs';
  static const String ownerNotifications = '/owner/notifications';

  // Worker Shell routes (tanpa Profil — seluruh akun Worker diatur oleh Owner)
  static const String workerDashboard = '/worker';
  static const String workerPos = '/worker/pos';
  static const String workerHistory = '/worker/history';

  // Shared POS, Transactions & Receipt routes (Owner & Worker) + Profile (Owner)
  static const String pos = '/pos';
  static const String posCashPayment = '/pos/cash';
  static const String posQrisPayment = '/pos/qris/:id';
  static const String transactions = '/transactions';
  static const String receipt = '/receipt/:id';
  static const String profile = '/profile';

  static String ownerProductRecipePath(int productId) =>
      '/owner/products/$productId/recipe';
  static String posQrisPaymentPath(int transactionId) =>
      '/pos/qris/$transactionId';
  static String receiptPath(int transactionId) => '/receipt/$transactionId';
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();

  ref.listen<AuthState>(authControllerProvider, (previous, next) {
    if (previous?.status != next.status ||
        previous?.user?.role != next.user?.role) {
      refreshNotifier.refresh();
    }
  });

  ref.listen<bool>(splashGateProvider, (previous, next) {
    if (previous != next) {
      refreshNotifier.refresh();
    }
  });

  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final splashCompleted = ref.read(splashGateProvider);
      final authState = ref.read(authControllerProvider);
      final location = state.matchedLocation;

      // Cold Start: tahan di Splash Screen hingga animasi pembuka selesai
      // DAN validasi sesi awal telah rampung. Setelah selesai, Splash Screen
      // tidak akan ditampilkan ulang selama proses aplikasi masih aktif.
      if (!splashCompleted || authState.status == AuthStatus.unknown) {
        return location == AppRoutes.splash ? null : AppRoutes.splash;
      }

      if (authState.status == AuthStatus.unauthenticated) {
        return location == AppRoutes.login ? null : AppRoutes.login;
      }

      final user = authState.user;
      if (user == null) {
        return AppRoutes.login;
      }

      if (location == AppRoutes.splash || location == AppRoutes.login) {
        return user.role.homeRoute;
      }

      final isOwnerOnlyRoute = location == AppRoutes.ownerDashboard ||
          location.startsWith('${AppRoutes.ownerDashboard}/') ||
          location == AppRoutes.profile ||
          location.startsWith('${AppRoutes.profile}/');
      if (user.role == UserRole.worker && isOwnerOnlyRoute) {
        return AppRoutes.workerDashboard;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        name: 'splash',
        pageBuilder: (context, state) => AppMotion.buildFadePage(
          state: state,
          child: const SplashScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: 'login',
        pageBuilder: (context, state) => AppMotion.buildFadePage(
          state: state,
          child: const LoginScreen(),
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => OwnerShellScaffold(
          location: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: AppRoutes.ownerDashboard,
            name: 'owner_dashboard',
            pageBuilder: (context, state) => AppMotion.buildPage(
              state: state,
              duration: AppMotion.fast,
              child: const OwnerHomeScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.ownerProducts,
            name: 'owner_products',
            pageBuilder: (context, state) => AppMotion.buildPage(
              state: state,
              duration: AppMotion.fast,
              child: const CatalogScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.ownerInventory,
            name: 'owner_inventory',
            pageBuilder: (context, state) => AppMotion.buildPage(
              state: state,
              duration: AppMotion.fast,
              child: const InventoryScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.ownerFinance,
            name: 'owner_finance',
            pageBuilder: (context, state) => AppMotion.buildPage(
              state: state,
              duration: AppMotion.fast,
              child: const FinanceScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.ownerMore,
            name: 'owner_more',
            pageBuilder: (context, state) => AppMotion.buildPage(
              state: state,
              duration: AppMotion.fast,
              child: const OwnerMoreScreen(),
            ),
          ),
        ],
      ),
      ShellRoute(
        builder: (context, state, child) => WorkerShellScaffold(
          location: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: AppRoutes.workerDashboard,
            name: 'worker_dashboard',
            pageBuilder: (context, state) => AppMotion.buildPage(
              state: state,
              duration: AppMotion.fast,
              child: const WorkerHomeScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.workerPos,
            name: 'worker_pos',
            pageBuilder: (context, state) => AppMotion.buildPage(
              state: state,
              duration: AppMotion.fast,
              child: const PosScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.workerHistory,
            name: 'worker_history',
            pageBuilder: (context, state) => AppMotion.buildPage(
              state: state,
              duration: AppMotion.fast,
              child: const TransactionHistoryScreen(),
            ),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.ownerWorkers,
        name: 'owner_workers',
        pageBuilder: (context, state) => AppMotion.buildPage(
          state: state,
          child: const WorkerManagementScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.ownerProductRecipe,
        name: 'owner_product_recipe',
        pageBuilder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          return AppMotion.buildPage(
            state: state,
            child: ProductRecipeScreen(productId: id),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.ownerSettings,
        name: 'owner_settings',
        pageBuilder: (context, state) => AppMotion.buildPage(
          state: state,
          child: const ShopSettingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.ownerActivityLogs,
        name: 'owner_activity_logs',
        pageBuilder: (context, state) => AppMotion.buildPage(
          state: state,
          child: const ActivityLogsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.ownerNotifications,
        name: 'owner_notifications',
        pageBuilder: (context, state) => AppMotion.buildPage(
          state: state,
          child: const NotificationsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.pos,
        name: 'shared_pos',
        pageBuilder: (context, state) => AppMotion.buildPage(
          state: state,
          child: const PosScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.posCashPayment,
        name: 'pos_cash_payment',
        pageBuilder: (context, state) => AppMotion.buildPage(
          state: state,
          child: const CashPaymentScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.posQrisPayment,
        name: 'pos_qris_payment',
        pageBuilder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          final initialTx = state.extra is PosTransaction
              ? state.extra as PosTransaction
              : null;
          return AppMotion.buildPage(
            state: state,
            child: QrisPaymentScreen(
              transactionId: id,
              initialTransaction: initialTx,
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.transactions,
        name: 'shared_transactions',
        pageBuilder: (context, state) => AppMotion.buildPage(
          state: state,
          child: const TransactionHistoryScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.receipt,
        name: 'transaction_receipt',
        pageBuilder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          final extraMap = state.extra is Map ? state.extra as Map : null;
          final fromPayment = extraMap?['fromPayment'] == true;
          return AppMotion.buildPage(
            state: state,
            child: ReceiptScreen(
              transactionId: id,
              fromPayment: fromPayment,
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.profile,
        name: 'profile',
        pageBuilder: (context, state) => AppMotion.buildPage(
          state: state,
          child: const ProfileScreen(),
        ),
      ),
    ],
  );
});
