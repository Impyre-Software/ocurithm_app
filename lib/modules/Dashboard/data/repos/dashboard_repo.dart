import 'package:ocurithm/modules/Billing/data/models/billing_models.dart';
import 'package:ocurithm/modules/Dashboard/data/models/dashboard_model.dart';

/// Money in and money out over a period (cycle 7 item 13).
typedef AccountingDashboard = ({
  BillsSummary income,
  Map<String, ({num count, num amount})> expenses,
});

abstract class DashboardRepo {
  /// Today's snapshot.
  Future<DashboardModel> daily({String? branch});

  /// Trends over a period; the server's default when no dates are given.
  Future<DashboardModel> analytics({DateTime? start, DateTime? end, String? branch});

  Future<AccountingDashboard> accounting(
      {required DateTime from, required DateTime to, String? branch});
}
