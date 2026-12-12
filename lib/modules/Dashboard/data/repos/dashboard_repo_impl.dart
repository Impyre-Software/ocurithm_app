import 'package:intl/intl.dart';
import 'package:ocurithm/core/api/api_handler.dart';
import 'package:ocurithm/modules/Billing/data/models/billing_models.dart';
import 'package:ocurithm/modules/Dashboard/data/models/dashboard_model.dart';
import 'dashboard_repo.dart';

/// The picked local day as `…T12:00:00Z`, which the API reads in the clinic's zone.
String dayAtNoonUtc(DateTime day) =>
    DateTime.utc(day.year, day.month, day.day, 12).toIso8601String();

class DashboardRepoImpl implements DashboardRepo {
  final ApiHandler _apiHandler = ApiHandler();

  Future<T> _get<T>(
      String path, Map<String, dynamic> query, T Function(Map<String, dynamic>) parse) async {
    final response = await _apiHandler.get<T>(
      path,
      queryParameters: query,
      cancelKey: path,
      fromJson: (json) => parse(Map<String, dynamic>.from(json as Map)),
    );
    if (response.success && response.data != null) return response.data!;
    throw Exception(response.message ?? 'Failed to fetch dashboard data');
  }

  @override
  Future<DashboardModel> daily({String? branch}) => _get(
      'dashboard/daily', {if (branch != null) 'branch': branch}, DashboardModel.fromJson);

  @override
  Future<DashboardModel> analytics({DateTime? start, DateTime? end, String? branch}) => _get(
      'dashboard',
      {
        'view': 'analytics',
        // A day key at noon UTC lands on the same calendar day in any clinic zone.
        if (start != null) 'startDate': dayAtNoonUtc(start),
        if (end != null) 'endDate': dayAtNoonUtc(end),
        if (branch != null) 'branch': branch,
      },
      DashboardModel.fromJson);

  @override
  Future<AccountingDashboard> accounting(
          {required DateTime from, required DateTime to, String? branch}) =>
      _get(
        'dashboard/accounting',
        {
          'from': DateFormat('yyyy-MM-dd').format(from),
          'to': DateFormat('yyyy-MM-dd').format(to),
          if (branch != null) 'branch': branch,
        },
        (json) => (
          income: BillsSummary.fromJson(Map<String, dynamic>.from(json['income'] as Map)),
          expenses: {
            for (final entry in (json['expenses'] as Map).entries)
              '${entry.key}': (
                count: (entry.value['count'] as num?) ?? 0,
                amount: (entry.value['amount'] as num?) ?? 0,
              ),
          },
        ),
      );
}
