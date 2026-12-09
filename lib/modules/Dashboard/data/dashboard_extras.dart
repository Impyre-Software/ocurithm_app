import 'package:ocurithm/core/api/api_handler.dart';
import 'package:ocurithm/core/api/clinic_scope.dart';

/// Money cards and breakdowns for the dashboard (cycle 6 item 1).
class DashboardMoney {
  DashboardMoney(this.json);

  final Map<String, dynamic> json;

  num _n(dynamic v) => v is num ? v : 0;
  Map<String, dynamic> get _cards => (json['cards'] as Map?)?.cast<String, dynamic>() ?? {};
  Map<String, dynamic> get _today => (json['today'] as Map?)?.cast<String, dynamic>() ?? {};

  num get collected => _n(_cards['collected']);
  num get expenses => _n(_cards['expenses']);
  num get doctorsCommission => _n(_cards['doctorsCommission']);
  num get earnings => _n(_cards['earnings']);
  num get net => _n(_cards['net']);
  num get owedToSources => _n(_cards['owedToSources']);
  num get dueFromSources => _n(_cards['dueFromSources']);
  num get todayCollected => _n(_today['collected']);
  num get todayExpenses => _n(_today['expenses']);
  num get todayNet => _n(_today['net']);

  List<({String date, num collected, num expenses})> get daily =>
      ((json['daily'] as List?) ?? const [])
          .map((x) => (
                date: (x['date'] ?? '').toString(),
                collected: _n(x['collected']),
                expenses: _n(x['expenses']),
              ))
          .toList();

  /// Branch name → collected per day, when compare is on.
  List<({String branch, List<({String date, num collected})> series})> get dailyByBranch =>
      ((json['dailyByBranch'] as List?) ?? const [])
          .map((b) => (
                branch: (b['branchName'] ?? '').toString(),
                series: ((b['series'] as List?) ?? const [])
                    .map((p) => (date: (p['date'] ?? '').toString(), collected: _n(p['collected'])))
                    .toList(),
              ))
          .toList();

  List<({String name, num amount, num? count})> breakdown(String key, {String nameKey = 'name'}) =>
      ((json[key] as List?) ?? const [])
          .map((x) => (
                name: (x[nameKey] ?? x['title'] ?? x['name'] ?? '—').toString(),
                amount: _n(x['amount']),
                count: x['count'] is num ? x['count'] as num : null,
              ))
          .toList();

  List<Map<String, dynamic>> get branches =>
      ((json['branches'] as List?) ?? const []).cast<Map<String, dynamic>>();
}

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

  String _noon(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day, 12).toIso8601String();

  Future<DashboardMoney> money(
      {DateTime? start, DateTime? end, String? branch, bool compare = false, String? clinic}) async {
    final result = await _api.get<DashboardMoney>(
      'dashboard/money',
      queryParameters: {
        if (start != null) 'startDate': _noon(start),
        if (end != null) 'endDate': _noon(end),
        if (branch != null && branch.isNotEmpty) 'branch': branch,
        if (compare && branch == null) 'compare': true,
      },
      cancelKey: 'dashboardMoney',
      options: ClinicScope.options(clinic),
      fromJson: (json) => DashboardMoney(Map<String, dynamic>.from(json as Map)),
    );
    if (result.success == true && result.data != null) return result.data!;
    throw Exception(result.message ?? 'Could not load the accounting figures');
  }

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
