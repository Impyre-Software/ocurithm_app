import '../../../core/api/api_handler.dart';

/// Attendance and salary settlement endpoints (cycle 6 item 12).
class AttendanceRepo {
  AttendanceRepo({ApiHandler? apiHandler}) : _api = apiHandler ?? ApiHandler();

  final ApiHandler _api;

  Future<Map<String, dynamic>> _get(String path, Map<String, dynamic>? query, String fallback) async {
    final result = await _api.get<Map<String, dynamic>>(path,
        queryParameters: query,
        fromJson: (json) => Map<String, dynamic>.from(json as Map));
    if (result.success == true && result.data != null) return result.data!;
    throw Exception(result.message ?? fallback);
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body, String fallback) async {
    final result = await _api.post<Map<String, dynamic>>(path,
        data: body, fromJson: (json) => Map<String, dynamic>.from((json ?? {}) as Map));
    if (result.success == true && result.data != null) return result.data!;
    throw Exception(result.message ?? fallback);
  }

  /// Today's `state` (`out`, `in`, `break` or `done`) and the session's `branch`.
  Future<Map<String, dynamic>> today(String userId) async {
    final data = await _get('attendance/today', {'users': userId}, 'Could not load attendance');
    final states = (data['states'] as Map?) ?? const {};
    return Map<String, dynamic>.from((states[userId] as Map?) ?? const {});
  }

  /// The `branches` a person can be checked in at, and the `default` one.
  Future<Map<String, dynamic>> branches(String userId) =>
      _get('attendance/$userId/branches', null, 'Could not load the branches');

  Future<Map<String, dynamic>> report(String from, String to, String? branch) => _get(
      'attendance/report',
      {'from': from, 'to': to, if (branch != null) 'branch': branch},
      'Could not load the report');

  Future<String> reportCsv(String from, String to, String? branch) async {
    final result = await _api.get<String>('attendance/report/export',
        queryParameters: {'from': from, 'to': to, if (branch != null) 'branch': branch},
        fromJson: (json) => json.toString());
    if (result.success == true && result.data != null) return result.data!;
    throw Exception(result.message ?? 'Could not export');
  }

  /// `check-in`, `check-out`, `break-start` or `break-end`.
  /// [at] is sent only when a time other than now was chosen (cycle 7).
  /// [branch] is where a check-in's session is worked.
  Future<void> mark(String userId, String action, {DateTime? at, String? branch}) => _post(
          'attendance/$userId/$action',
          {
            if (at != null) 'at': at.toUtc().toIso8601String(),
            if (branch != null) 'branch': branch,
          },
          'Could not record that')
      .then((_) {});

  Future<Map<String, dynamic>> days(String userId, String from, String to) =>
      _get('attendance/$userId', {'from': from, 'to': to}, 'Could not load the days');

  Future<void> fixDay(String id, {String? checkIn, String? checkOut}) async {
    final result = await _api.patch<dynamic>('attendance/days/$id',
        data: {if (checkIn != null) 'checkIn': checkIn, 'checkOut': checkOut},
        fromJson: (json) => json ?? true);
    if (result.success != true) throw Exception(result.message ?? 'Could not save the day');
  }

  Future<void> setBranch(String id, String branch) async {
    final result = await _api.patch<dynamic>('attendance/days/$id',
        data: {'branch': branch}, fromJson: (json) => json ?? true);
    if (result.success != true) throw Exception(result.message ?? 'Could not change the branch');
  }

  Future<void> deleteDay(String id) async {
    final result = await _api.delete<dynamic>('attendance/days/$id', fromJson: (json) => json ?? true);
    if (result.success != true) throw Exception(result.message ?? 'Could not delete the day');
  }

  Future<Map<String, dynamic>> preview(String userId, String from, String to,
          {num? approvedOvertimeHours}) =>
      _get(
          'attendance/$userId/settlement-preview',
          {
            'from': from,
            'to': to,
            if (approvedOvertimeHours != null) 'approvedOvertimeHours': approvedOvertimeHours,
          },
          'Could not load the period');

  Future<void> settle(String userId, Map<String, dynamic> body) =>
      _post('attendance/$userId/settle', body, 'Could not record the salary').then((_) {});

  Future<List<Map<String, dynamic>>> settlements(String userId) async {
    final data = await _get('attendance/$userId/settlements', null, 'Could not load settlements');
    return ((data['settlements'] as List?) ?? const []).cast<Map<String, dynamic>>();
  }

  Future<void> cancelSettlement(String id) async {
    final result = await _api.delete<dynamic>('attendance/settlements/$id', fromJson: (json) => json ?? true);
    if (result.success != true) throw Exception(result.message ?? 'Could not undo the settlement');
  }
}
