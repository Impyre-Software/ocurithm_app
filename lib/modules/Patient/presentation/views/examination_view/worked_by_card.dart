import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Who did the work on a visit (cycle 5 item 4), from the examination detail's
/// `workedBy`: the primary, the assistant, and a short timeline (each pass in
/// the examination view, each save with its reasons, submit, finalize).
/// On screen only; prints stay with the primary doctor.
class WorkedBy {
  WorkedBy({this.primary, this.assistant, this.timeline = const []});

  final String? primary;
  final String? assistant;
  final List<WorkedByEntry> timeline;

  static WorkedBy? fromJson(dynamic json) {
    if (json is! Map) return null;
    String? name(dynamic v) => v is Map ? v['name']?.toString() : null;
    return WorkedBy(
      primary: name(json['primary']),
      assistant: name(json['assistant']),
      timeline: json['timeline'] is List
          ? (json['timeline'] as List)
              .whereType<Map>()
              .map(WorkedByEntry.fromJson)
              .where((e) => e.by != null)
              .toList()
          : const [],
    );
  }
}

class WorkedByEntry {
  WorkedByEntry({required this.event, this.by, this.at, this.startedAt, this.closedAt, this.reasons = const []});

  final String event;
  final String? by;
  final DateTime? at;
  final DateTime? startedAt;
  final DateTime? closedAt;
  final List<String> reasons;

  static DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

  factory WorkedByEntry.fromJson(Map json) => WorkedByEntry(
        event: (json['event'] ?? '').toString(),
        by: json['by'] is Map ? json['by']['name']?.toString() : null,
        at: _date(json['at']),
        startedAt: _date(json['startedAt']),
        closedAt: _date(json['closedAt']),
        reasons: json['reasons'] is List ? (json['reasons'] as List).map((r) => r.toString()).toList() : const [],
      );

  String get verb => switch (event) {
        'saved' => 'Saved by',
        'submitted' => 'Submitted by',
        'finalized' => 'Finalized by',
        _ => 'Examined by',
      };
}

class WorkedByCard extends StatelessWidget {
  const WorkedByCard({super.key, required this.workedBy});

  final WorkedBy? workedBy;

  @override
  Widget build(BuildContext context) {
    final w = workedBy;
    if (w == null || w.primary == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.65);
    final fmt = DateFormat('d MMM HH:mm');
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Examined by', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text.rich(TextSpan(children: [
              TextSpan(text: 'Dr. ${w.primary}'),
              if (w.assistant != null)
                TextSpan(text: ' · assisted by Dr. ${w.assistant}', style: TextStyle(color: muted)),
            ])),
            for (final e in w.timeline)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 8),
                child: Text(
                  '${e.verb} ${e.by} · '
                  '${e.event == 'opened' && e.startedAt != null ? '${fmt.format(e.startedAt!)}${e.closedAt != null ? '–${DateFormat('HH:mm').format(e.closedAt!)}' : ''}' : (e.at != null ? fmt.format(e.at!) : '')}'
                  '${e.reasons.isNotEmpty ? ' · ${e.reasons.join(', ')}' : ''}',
                  style: TextStyle(fontSize: 13, color: muted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
