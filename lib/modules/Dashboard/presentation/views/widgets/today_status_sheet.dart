import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../data/dashboard_extras.dart';

/// Today's appointments of one status: patient, reserved time, and the status's own
/// detail (cancellation reason, save reason, arrival time). Mirrors web's popup.
Future<void> showTodayStatusSheet(
  BuildContext context, {
  required String status,
  required String label,
  String? branch,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _TodayStatusSheet(status: status, label: label, branch: branch),
  );
}

class _TodayStatusSheet extends StatefulWidget {
  const _TodayStatusSheet({required this.status, required this.label, this.branch});

  final String status;
  final String label;
  final String? branch;

  @override
  State<_TodayStatusSheet> createState() => _TodayStatusSheetState();
}

class _TodayStatusSheetState extends State<_TodayStatusSheet> {
  late final Future<List<TodayAppointmentRow>> _future =
      DashboardExtrasRepo().todayAppointments(widget.status, branch: widget.branch);

  String _detail(TodayAppointmentRow row) {
    if (row.status == 'Cancelled' && row.cancelReason != null) {
      return 'Reason: ${row.cancelReason}';
    }
    if (row.status == 'Saved' && row.saveReason != null) {
      return 'Saved: ${row.saveReason}';
    }
    if (row.arrivedAt != null) {
      return 'Arrived at ${DateFormat('h:mm a').format(row.arrivedAt!)}';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.label} today',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Flexible(
              child: FutureBuilder<List<TodayAppointmentRow>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(snapshot.error.toString().replaceFirst('Exception: ', ''),
                          style: const TextStyle(color: Colors.red)),
                    );
                  }
                  final rows = snapshot.data ?? const [];
                  if (rows.isEmpty) {
                    return const Padding(padding: EdgeInsets.all(16), child: Text('Nothing here.'));
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final row = rows[index];
                      final detail = _detail(row);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(row.patient, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          [row.details, detail].where((x) => x.isNotEmpty).join('\n'),
                        ),
                        isThreeLine: detail.isNotEmpty && row.details.isNotEmpty,
                        trailing: Text(
                          row.datetime == null ? '' : DateFormat('h:mm a').format(row.datetime!),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
