import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/utils/snackbar_service.dart';
import '../../../core/widgets/scaffold_style.dart';
import '../../Billing/data/models/billing_models.dart';
import '../data/attendance_repo.dart';
import '../data/finance_repo.dart';
import 'finance_widgets.dart';

/// Hours and pay per person and branch (cycle 8), with a CSV copy.
class AttendanceReportView extends StatefulWidget {
  const AttendanceReportView({super.key});

  @override
  State<AttendanceReportView> createState() => _AttendanceReportViewState();
}

class _AttendanceReportViewState extends State<AttendanceReportView> {
  final _repo = AttendanceRepo();
  DateTimeRange _period = thisMonth();
  String? _branch;
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _repo.report(
          FinanceRepo.day(_period.start), FinanceRepo.day(_period.end), _branch);
      if (request == _request) _data = data;
    } catch (e) {
      if (request == _request) _error = errorText(e);
    }
    if (mounted && request == _request) setState(() => _loading = false);
  }

  Future<void> _copyCsv() async {
    try {
      final csv = await _repo.reportCsv(
          FinanceRepo.day(_period.start), FinanceRepo.day(_period.end), _branch);
      await Clipboard.setData(ClipboardData(text: csv));
      if (mounted) SnackbarService.showSuccess(context, message: 'CSV copied. Paste it into a sheet.');
    } catch (e) {
      if (mounted) SnackbarService.showError(context, message: errorText(e));
    }
  }

  static String _hours(dynamic value) {
    final total = ((value is num ? value : 0) * 60).round();
    return '${total ~/ 60}h ${(total % 60).toString().padLeft(2, '0')}m';
  }

  static String _money(dynamic value) => value is num ? formatMoney(value) : '—';

  static String _branchName(Map<String, dynamic> item) =>
      (item['branch'] as Map?)?['name']?.toString() ?? 'Unassigned';

  @override
  Widget build(BuildContext context) {
    final rows = ((_data?['rows'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final branches = ((_data?['branches'] as List?) ?? const []).cast<Map<String, dynamic>>();
    const bold = TextStyle(fontWeight: FontWeight.bold);

    return CustomScaffold(
      title: 'Attendance Report',
      actions: [
        IconButton(tooltip: 'Copy CSV', icon: const Icon(Icons.copy_all_outlined), onPressed: _copyCsv),
      ],
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.date_range),
              label: Text('${shortDate.format(_period.start)} → ${shortDate.format(_period.end)}'),
              onPressed: () async {
                final picked = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                    initialDateRange: _period);
                if (picked != null) {
                  _period = picked;
                  _load();
                }
              },
            ),
            const SizedBox(height: 8),
            BranchFilterField(
              value: _branch,
              onChanged: (value) {
                _branch = value;
                _load();
              },
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              ListMessage(_error!)
            else if (rows.isEmpty)
              const ListMessage('No attendance in this period.')
            else ...[
              for (final group in branches)
                Card(
                  child: ListTile(
                    title: Text(_branchName(group), style: bold),
                    subtitle: Text('${group['people']} people · ${group['sessions']} sessions\n'
                        '${_hours(group['hours'])} · overtime ${_hours(group['overtimeHours'])}\n'
                        'Paid ${_money(group['paidAmount'])} · Not paid ${_money(group['unpaidAmount'])}'),
                  ),
                ),
              const Divider(height: 24),
              for (final row in rows)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text('${(row['user'] as Map?)?['name']} · ${_branchName(row)}'),
                    subtitle: Text([
                      '${row['days']} day(s), ${row['sessions']} session(s)',
                      '${_hours(row['hours'])} (overtime ${_hours(row['overtimeHours'])})',
                      'Paid ${_money(row['paidAmount'])} · Not paid ${_money(row['unpaidAmount'])}',
                      if ((row['incomplete'] as num? ?? 0) > 0) '${row['incomplete']} with no check-out',
                    ].join('\n')),
                  ),
                ),
              Text(
                'Amounts not paid yet are estimates at the current rates, with all overtime counted.'
                '${_data?['costHidden'] == true ? ' Pay is hidden for people whose rates you cannot see.' : ''}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
