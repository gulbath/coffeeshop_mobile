import '../entities/owner_dashboard_summary.dart';

abstract interface class OwnerDashboardRepository {
  Future<OwnerDashboardSummary> getOwnerDashboard();
}
