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

  /// `out`, `in`, `break` or `done`.
  Future<String> state(String userId) async {
    final data = await _get('attendance/today', {'users': userId}, 'Could not load attendance');
    final states = (data['states'] as Map?) ?? const {};
    return ((states[userId] as Map?)?['state'] ?? 'out').toString();
  }

  /// `check-in`, `check-out`, `break-start` or `break-end`.
  /// [at] is sent only when a time other than now was chosen (cycle 7).
  Future<void> mark(String userId, String action, {DateTime? at}) => _post(
          'attendance/$userId/$action',
          {if (at != null) 'at': at.toUtc().toIso8601String()},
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

  Future<void> deleteDay(String id) async {
    final result = await _api.delete<dynamic>('attendance/days/$id', fromJson: (json) => json ?? true);
    if (result.success != true) throw Exception(result.message ?? 'Could not delete the day');
  }

  Future<Map<String, dynamic>> preview(String userId, String from, String to) =>
      _get('attendance/$userId/settlement-preview', {'from': from, 'to': to},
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
