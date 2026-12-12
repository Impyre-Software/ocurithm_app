import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/utils/services_locator.dart';
import '../../../../Examination/data/model/patient_overview_model.dart';
import '../../../../Examination/data/repos/examination_repo.dart';

/// How a booking ended (cycle 7 item 9). There is no "absent" status: a no-show
/// is a cancellation with the `no_show` reason.
String _groupOf(PatientAppointment visit) {
  if (visit.status == 'Examined' || visit.status == 'Completed') return 'Examined';
  if (visit.status == 'Cancelled') {
    return visit.cancellationCode == 'no_show' ? 'Absent' : 'Cancelled';
  }
  return 'Open';
}

/// The patient's bookings: how many ended how, and the list behind each number.
class PatientAppointmentsCard extends StatefulWidget {
  const PatientAppointmentsCard({super.key, required this.patientId});
  final String patientId;

  @override
  State<PatientAppointmentsCard> createState() => _PatientAppointmentsCardState();
}

class _PatientAppointmentsCardState extends State<PatientAppointmentsCard> {
  late final Future<PatientOverviewModel> _future =
      sl<ExaminationRepo>().getPatientOverview(patientId: widget.patientId);
  String? _filter;

  static const _colors = {
    'Examined': Colors.green,
    'Cancelled': Colors.red,
    'Absent': Colors.orange,
    'Open': Colors.blue,
  };

  DateTime? _date(PatientAppointment visit) =>
      DateTime.tryParse(visit.date ?? '')?.toLocal();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<PatientOverviewModel>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) return const Text('Unable to load the appointments.');

        final visits = snapshot.data!.appointments;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        int countOf(String group) => visits.where((v) => _groupOf(v) == group).length;
        final stale = visits
            .where((v) => _groupOf(v) == 'Open' && (_date(v)?.isBefore(today) ?? false))
            .length;
        final shown =
            _filter == null ? visits : visits.where((v) => _groupOf(v) == _filter).toList();

        Widget chip(String? group, int count) => ChoiceChip(
              label: Text('${group ?? 'Total'} $count',
                  style: TextStyle(color: _colors[group], fontWeight: FontWeight.w600)),
              selected: _filter == group,
              onSelected: (_) => setState(() => _filter = _filter == group ? null : group),
            );

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Appointments',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    chip(null, visits.length),
                    for (final group in _colors.keys) chip(group, countOf(group)),
                  ],
                ),
                if (stale > 0)
                  Text('$stale past, not closed', style: theme.textTheme.bodySmall),
                const SizedBox(height: 4),
                if (shown.isEmpty)
                  Text('No appointments here.', style: theme.textTheme.bodySmall)
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: shown.length,
                      itemBuilder: (context, index) {
                        final visit = shown[index];
                        final date = _date(visit);
                        final reason = visit.statusReason;
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(date == null
                              ? '—'
                              : DateFormat('d MMM yyyy, h:mm a').format(date)),
                          subtitle: Text([visit.typeName, visit.doctorName, visit.branchName]
                              .whereType<String>()
                              .join(' · ')),
                          trailing: Text([visit.status, reason].whereType<String>().join(' · ')),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
