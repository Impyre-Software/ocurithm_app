/// Assistant doctors (cycle 5 item 1): the candidates at a branch with what they
/// are busy with at a time, and setting / changing / removing an appointment's
/// assistant. Removing one from a shared pair answers 409 `confirmRequired`
/// (the primary's other appointment then would have no assistant).
library;

import '../../../../core/api/api_constants.dart';
import '../../../../core/api/api_handler.dart';

class AssistantBusy {
  AssistantBusy({
    required this.start,
    required this.end,
    this.patient,
    required this.role,
  });

  final DateTime start;
  final DateTime end;
  final String? patient;
  final String role;

  factory AssistantBusy.fromJson(Map<String, dynamic> json) => AssistantBusy(
        start: DateTime.parse(json['start']).toLocal(),
        end: DateTime.parse(json['end']).toLocal(),
        patient: json['patient'],
        role: json['role'] ?? 'primary',
      );
}

class AssistantCandidate {
  AssistantCandidate({required this.id, required this.name, this.busy = const []});

  final String id;
  final String name;
  final List<AssistantBusy> busy;

  factory AssistantCandidate.fromJson(Map<String, dynamic> json) =>
      AssistantCandidate(
        id: json['id'].toString(),
        name: (json['name'] ?? '').toString(),
        busy: json['busy'] is List
            ? (json['busy'] as List)
                .map((b) => AssistantBusy.fromJson(Map<String, dynamic>.from(b)))
                .toList()
            : const [],
      );

  String get busyText => busy
      .map((b) =>
          '${_hhmm(b.start)}–${_hhmm(b.end)}${b.patient != null ? ' (${b.patient}${b.role == 'assistant' ? ', assisting' : ''})' : ''}')
      .join(', ');

  static String _hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

/// The outcome of setting the assistant: done, a warning to confirm, or an error.
class SetAssistantResult {
  SetAssistantResult.ok() : ok = true, warning = null, error = null;
  SetAssistantResult.warning(this.warning) : ok = false, error = null;
  SetAssistantResult.error(this.error) : ok = false, warning = null;

  final bool ok;
  final String? warning;
  final String? error;

  bool get needsConfirm => warning != null;
}

class AssistantRepo {
  final ApiHandler _api = ApiHandler();

  Future<List<AssistantCandidate>> candidates({
    required String branch,
    required String doctor,
    DateTime? datetime,
    String? examinationType,
    String? appointment,
  }) async {
    final response = await _api.get<dynamic>(
      '${ApiConstants.appointments}/assistant-candidates',
      queryParameters: {
        'branch': branch,
        'doctor': doctor,
        if (datetime != null) 'datetime': datetime.toUtc().toIso8601String(),
        if (examinationType != null) 'examinationType': examinationType,
        if (appointment != null) 'appointment': appointment,
      },
      fromJson: (json) => json,
    );
    if (!response.success || response.data == null) {
      throw Exception(response.message ?? 'Failed to load doctors');
    }
    final doctors = (response.data as Map)['doctors'];
    if (doctors is! List) return const [];
    return doctors
        .map((d) => AssistantCandidate.fromJson(Map<String, dynamic>.from(d)))
        .toList();
  }

  Future<SetAssistantResult> setAssistant({
    required String appointmentId,
    required String? assistantDoctor,
    bool confirm = false,
  }) async {
    final response = await _api.patch<dynamic>(
      '${ApiConstants.appointments}/$appointmentId/assistant',
      data: {
        'assistantDoctor': assistantDoctor,
        if (confirm) 'confirm': true,
      },
      fromJson: (json) => json,
    );
    if (response.success) return SetAssistantResult.ok();
    final raw = response.rawData;
    if (response.statusCode == 409 &&
        raw is Map &&
        raw['details'] is Map &&
        (raw['details'] as Map)['code'] == 'confirmRequired') {
      return SetAssistantResult.warning(
          (raw['error'] ?? response.message ?? 'Confirm the change').toString());
    }
    return SetAssistantResult.error(response.message ?? 'Could not change the assistant');
  }
}
