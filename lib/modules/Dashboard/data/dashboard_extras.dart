import 'package:ocurithm/core/api/api_handler.dart';

/// One row of the status popup.
class TodayAppointmentRow {
  TodayAppointmentRow(this.json);

  final Map<String, dynamic> json;

  String get patient => (json['patientName'] ?? '').toString();
  String get details => [json['examinationType'], json['doctorName'], json['branchName']]
      .where((x) => x != null && x.toString().isNotEmpty)
      .join(' · ');
  DateTime? get datetime => DateTime.tryParse((json['datetime'] ?? '').toString())?.toLocal();
  DateTime? get arrivedAt => DateTime.tryParse((json['arrivedAt'] ?? '').toString())?.toLocal();
  String get status => (json['status'] ?? '').toString();
  String? get cancelReason {
    final reason = json['cancellationReason'];
    if (reason is! Map) return null;
    final note = reason['note']?.toString() ?? '';
    return note.isEmpty ? reason['code']?.toString() : '${reason['code']} — $note';
  }

  String? get saveReason => (json['saveReason'] as Map?)?['name']?.toString();
}

class DashboardExtrasRepo {
  final ApiHandler _api = ApiHandler();

  Future<List<TodayAppointmentRow>> todayAppointments(String status, {String? branch}) async {
    final result = await _api.get<List<TodayAppointmentRow>>(
      'dashboard/today-appointments',
      queryParameters: {
        'status': status,
        if (branch != null && branch.isNotEmpty) 'branch': branch,
      },
      cancelKey: 'dashboardToday',
      fromJson: (json) => ((json as Map)['appointments'] as List)
          .map((x) => TodayAppointmentRow(Map<String, dynamic>.from(x as Map)))
          .toList(),
    );
    if (result.success == true && result.data != null) return result.data!;
    throw Exception(result.message ?? 'Could not load the list');
  }
}
