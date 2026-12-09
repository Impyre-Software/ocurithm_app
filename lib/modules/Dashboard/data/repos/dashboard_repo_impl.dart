import 'package:ocurithm/core/api/api_handler.dart';
import 'package:ocurithm/modules/Dashboard/data/models/dashboard_model.dart';
import 'dashboard_repo.dart';

/// The picked local day as `…T12:00:00Z`, which the API reads in the clinic's zone.
String dayAtNoonUtc(DateTime day) =>
    DateTime.utc(day.year, day.month, day.day, 12).toIso8601String();

class DashboardRepoImpl implements DashboardRepo {
  final ApiHandler _apiHandler = ApiHandler();

  @override
  Future<DashboardModel> getDashboard({
    DateTime? start,
    DateTime? end,
    String? branch,
    bool compare = false,
  }) async {
    try {
      Map<String, dynamic> query = {
        // A day key at noon UTC lands on the same calendar day in any clinic zone.
        if (start != null) "startDate": dayAtNoonUtc(start),
        if (end != null) "endDate": dayAtNoonUtc(end),
        if (branch != null && branch.isNotEmpty) "branch": branch,
        if (compare && branch == null) "compare": true,
      };

      final response = await _apiHandler.get<DashboardModel>(
        'dashboard',
        queryParameters: query,
        cancelKey: 'getDashboard',
        fromJson: (json) => DashboardModel.fromJson(json),
      );

      if (response.success && response.data != null) {
        return response.data!;
      } else {
        throw Exception(response.message ?? 'Failed to fetch dashboard data');
      }
    } catch (e) {
      rethrow;
    }
  }
}
