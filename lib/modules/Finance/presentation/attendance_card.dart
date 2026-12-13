import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/capability_keys.dart';
import '../../../core/utils/capability_services.dart';
import '../../../core/utils/snackbar_service.dart';
import '../../Billing/data/models/billing_models.dart';
import '../data/attendance_repo.dart';
import '../data/finance_models.dart';
import '../data/finance_repo.dart';
import 'finance_widgets.dart';

bool get canManageAttendance =>
    CapabilityServices.hasCapability(CapabilityKeys.manageAttendance) ||
    CapabilityServices.hasCapability(CapabilityKeys.manageCapability);

String _hm(DateTime? time) => time == null ? '—' : DateFormat('HH:mm').format(time);
String _hours(num hours) {
  final total = (hours * 60).round();
  return '${total ~/ 60}h ${(total % 60).toString().padLeft(2, '0')}m';
}

/// A list row's shortcut to one person's attendance. Hidden without
/// `manageAttendance` or without a user account to record it on.
class AttendanceButton extends StatelessWidget {
  const AttendanceButton({super.key, required this.userId, this.userName});

  final String? userId;
  final String? userName;

  @override
  Widget build(BuildContext context) {
    final id = userId;
    if (!canManageAttendance || id == null) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Attendance',
      icon: const Icon(Icons.access_time),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (userName != null)
                Text(userName!, style: Theme.of(context).textTheme.titleLarge),
              AttendanceCard(userId: id, userName: userName, standalone: true),
            ],
          ),
        ),
      ),
    );
  }
}

/// Attendance and salary for one person (cycle 6 item 12), shown on the doctor,
/// receptionist, admin-profile and employee screens next to their Pay card. Hidden
/// without `manageAttendance` or until an hourly rate and daily hours are set.
class AttendanceCard extends StatefulWidget {
  const AttendanceCard(
      {super.key, required this.userId, this.userName, this.standalone = false});

  final String userId;
  final String? userName;

  /// Alone in a sheet, where it must say it is loading or unavailable instead of
  /// hiding as it does inside a form.
  final bool standalone;

  @override
  State<AttendanceCard> createState() => _AttendanceCardState();
}

class _AttendanceCardState extends State<AttendanceCard> {
  final _repo = AttendanceRepo();
  PayRates? _rates;
  String _state = 'out';
  String? _branchName;
  List<Map<String, dynamic>> _days = [];
  List<Map<String, dynamic>> _settlements = [];
  bool _loading = true;
  bool _busy = false;

  bool get _ready => _rates?.hourlyRate != null && _rates?.dailyHours != null;

  @override
  void initState() {
    super.initState();
    if (canManageAttendance) _load();
  }

  Future<void> _load() async {
    try {
      _rates ??= await FinanceRepo().payRates(widget.userId);
      if (_ready) {
        final now = DateTime.now();
        final from = FinanceRepo.day(now.subtract(const Duration(days: 13)));
        final results = await Future.wait([
          _repo.today(widget.userId),
          _repo.days(widget.userId, from, FinanceRepo.day(now)),
          _repo.settlements(widget.userId),
        ]);
        final today = results[0] as Map;
        _state = (today['state'] ?? 'out').toString();
        _branchName = (today['branch'] as Map?)?['name']?.toString();
        _days = ((results[1] as Map)['days'] as List).cast<Map<String, dynamic>>().reversed.toList();
        _settlements = results[2] as List<Map<String, dynamic>>;
      }
    } catch (_) {
      _rates = null;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      await _load();
    } catch (e) {
      if (mounted) SnackbarService.showError(context, message: errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Confirms one mark with its time: now by default, or earlier when it was not
  /// recorded in time (cycle 7 item 7).
  Future<void> _mark(String action, String title) async {
    // A check-in also chooses where the session is worked (cycle 8).
    var branches = <Map<String, dynamic>>[];
    String? branch;
    if (action == 'check-in') {
      setState(() => _busy = true);
      try {
        final data = await _repo.branches(widget.userId);
        branches = ((data['branches'] as List?) ?? const []).cast<Map<String, dynamic>>();
        branch = data['default']?.toString();
      } catch (e) {
        if (mounted) SnackbarService.showError(context, message: errorText(e));
        return;
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      if (!mounted) return;
    }
    final now = DateTime.now();
    var chosen = now;
    var changed = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (branches.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  initialValue: branch,
                  isExpanded: true,
                  hint: const Text('Choose a branch'),
                  decoration: const InputDecoration(
                      labelText: 'Branch', border: OutlineInputBorder()),
                  items: branches
                      .map((b) => DropdownMenuItem(
                          value: '${b['id']}', child: Text('${b['name']}')))
                      .toList(),
                  onChanged: (value) => setDialog(() => branch = value),
                ),
                const SizedBox(height: 12),
              ],
              OutlinedButton.icon(
                icon: const Icon(Icons.schedule),
                label: Text(DateFormat('d MMM yyyy, HH:mm').format(chosen)),
                onPressed: () async {
                  final picked = await _pick(chosen);
                  if (picked == null || !dialogContext.mounted) return;
                  setDialog(() {
                    chosen = picked;
                    changed = true;
                  });
                },
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: branches.isNotEmpty && branch == null
                    ? null
                    : () => Navigator.pop(dialogContext, true),
                child: const Text('Confirm')),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    if (changed && chosen.isAfter(DateTime.now())) {
      SnackbarService.showError(context, message: 'The time cannot be in the future.');
      return;
    }
    await _run(() =>
        _repo.mark(widget.userId, action, at: changed ? chosen : null, branch: branch));
  }

  Future<void> _changeBranch(Map<String, dynamic> day) async {
    try {
      final data = await _repo.branches(widget.userId);
      if (!mounted) return;
      final branches = ((data['branches'] as List?) ?? const []).cast<Map<String, dynamic>>();
      final picked = await showDialog<String>(
        context: context,
        builder: (dialogContext) => SimpleDialog(
          title: Text('Branch on ${day['date']}'),
          children: [
            for (final b in branches)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialogContext, '${b['id']}'),
                child: Text('${b['name']}'),
              ),
          ],
        ),
      );
      if (picked != null) await _run(() => _repo.setBranch('${day['id']}', picked));
    } catch (e) {
      if (mounted) SnackbarService.showError(context, message: errorText(e));
    }
  }

  Future<void> _fix(Map<String, dynamic> day) async {
    final checkIn = DateTime.tryParse('${day['checkIn']}')?.toLocal();
    final checkOut = DateTime.tryParse('${day['checkOut']}')?.toLocal();
    if (checkIn == null) return;
    final newIn = await _pick(checkIn);
    if (newIn == null) return;
    final newOut = await _pick(checkOut ?? newIn);
    await _run(() => _repo.fixDay('${day['id']}',
        checkIn: newIn.toUtc().toIso8601String(), checkOut: newOut?.toUtc().toIso8601String()));
  }

  Future<DateTime?> _pick(DateTime initial) async {
    final date = await showDatePicker(
        context: context, initialDate: initial, firstDate: DateTime(2020), lastDate: DateTime.now());
    if (date == null || !mounted) return null;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.standalone && canManageAttendance && (_loading || _rates == null)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: _loading
              ? const CircularProgressIndicator()
              : const Text('Attendance unavailable'),
        ),
      );
    }
    if (!canManageAttendance || _loading || _rates == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    if (!_ready) {
      return Card(
        margin: const EdgeInsets.symmetric(vertical: 8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text('Set an hourly rate and daily hours in Pay to track attendance and settle salary.',
              style: theme.textTheme.bodySmall),
        ),
      );
    }
    const labels = {'out': 'Not checked in', 'in': 'Checked in', 'break': 'On a break', 'done': 'Checked out'};
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Attendance',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                ),
                OutlinedButton(
                  onPressed: () async {
                    await showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      builder: (_) => SettleSalarySheet(userId: widget.userId, userName: widget.userName),
                    );
                    _load();
                  },
                  child: const Text('Settle salary'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(
                    label: Text([
                  labels[_state] ?? _state,
                  if ((_state == 'in' || _state == 'break') && _branchName != null) _branchName!,
                ].join(' · '))),
                if (_state == 'out' || _state == 'done')
                  FilledButton(
                      onPressed: _busy ? null : () => _mark('check-in', 'Check in'),
                      child: const Text('Check in')),
                if (_state == 'in') ...[
                  OutlinedButton(
                      onPressed: _busy ? null : () => _mark('break-start', 'Start break'),
                      child: const Text('Start break')),
                  FilledButton(
                      onPressed: _busy ? null : () => _mark('check-out', 'Check out'),
                      child: const Text('Check out')),
                ],
                if (_state == 'break')
                  FilledButton(
                      onPressed: _busy ? null : () => _mark('break-end', 'End break'),
                      child: const Text('End break')),
              ],
            ),
            const Divider(height: 24),
            if (_days.isEmpty)
              Text('No attendance in the last two weeks.', style: theme.textTheme.bodySmall)
            else
              ..._days.map((day) {
                final settled = day['settlement'] != null;
                final checkIn = DateTime.tryParse('${day['checkIn']}')?.toLocal();
                final checkOut = DateTime.tryParse('${day['checkOut']}')?.toLocal();
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${day['date']}'),
                  subtitle: Text('${(day['branch'] as Map?)?['name'] ?? 'Unassigned'} · '
                      '${_hm(checkIn)} → ${checkOut == null ? 'open' : _hm(checkOut)}'
                      ' · ${(day['breaks'] as List?)?.length ?? 0} break(s)'),
                  trailing: settled
                      ? const Chip(label: Text('Paid'))
                      : Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                              tooltip: 'Change branch',
                              icon: const Icon(Icons.store_outlined),
                              onPressed: _busy ? null : () => _changeBranch(day)),
                          IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: _busy ? null : () => _fix(day)),
                          IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: _busy ? null : () => _run(() => _repo.deleteDay('${day['id']}'))),
                        ]),
                );
              }),
            if (_settlements.isNotEmpty) ...[
              const Divider(height: 24),
              Text('Settlements', style: theme.textTheme.titleSmall),
              ..._settlements.map((row) {
                final expenses =
                    ((row['expenses'] as List?) ?? const []).cast<Map<String, dynamic>>();
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${row['from']} → ${row['to']} · ${formatMoney(row['total'] as num?)}'),
                  subtitle: Text(expenses
                      .map((e) => [
                            e['branchName'],
                            e['expenseNumber'],
                            formatMoney(e['total'] as num?),
                            e['status'],
                          ].where((x) => x != null).join(' · '))
                      .join('\n')),
                  trailing: expenses.any((e) => e['status'] == 'approved')
                      ? null
                      : TextButton(
                          onPressed: _busy ? null : () => _run(() => _repo.cancelSettlement('${row['id']}')),
                          child: const Text('Undo')),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}

/// Settle a salary: pick the period, read the day table and totals, then record the
/// payment (account, Salary category when there is one, approved overtime). The
/// expense always waits for approval.
class SettleSalarySheet extends StatefulWidget {
  const SettleSalarySheet({super.key, required this.userId, this.userName});

  final String userId;
  final String? userName;

  @override
  State<SettleSalarySheet> createState() => _SettleSalarySheetState();
}

class _SettleSalarySheetState extends State<SettleSalarySheet> {
  final _repo = AttendanceRepo();
  late DateTimeRange _range = DateTimeRange(
    start: DateTime(DateTime.now().year, DateTime.now().month, 1),
    end: DateTime.now(),
  );
  Map<String, dynamic>? _preview;
  String? _error;
  bool _loading = true;
  bool _paying = false;
  bool _saving = false;
  List<Option> _accounts = [];
  List<ExpenseCategory> _categories = [];
  String? _account;
  String? _category;
  List<Map<String, dynamic>> _branches = [];
  int _splitRequest = 0;
  final _approved = TextEditingController();
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _approved.dispose();
    _note.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _salary => (_preview?['salary'] as Map?)?.cast<String, dynamic>() ?? {};
  num _n(dynamic v) => v is num ? v : 0;
  num get _calcOvertime => _n(_salary['calculatedOvertimeHours']);
  num get _approvedHours {
    final typed = num.tryParse(_approved.text.trim());
    final value = typed ?? _calcOvertime;
    return value < 0 ? 0 : (value > _calcOvertime ? _calcOvertime : value);
  }

  num get _overtimeAmount => ((_approvedHours * _n(_salary['overtimeHourlyRate'])) * 100).round() / 100;
  num get _total => ((_n(_salary['baseAmount']) + _overtimeAmount) * 100).round() / 100;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _preview = await _repo.preview(
          widget.userId, FinanceRepo.day(_range.start), FinanceRepo.day(_range.end));
      _approved.clear();
      _splitRequest++;
      _branches = _branchesOf(_preview);
    } catch (e) {
      _error = errorText(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> _branchesOf(Map<String, dynamic>? preview) =>
      ((preview?['branches'] as List?) ?? const []).cast<Map<String, dynamic>>();

  /// The server shares the approved overtime between the branches.
  Future<void> _splitAgain() async {
    final request = ++_splitRequest;
    try {
      final preview = await _repo.preview(
          widget.userId, FinanceRepo.day(_range.start), FinanceRepo.day(_range.end),
          approvedOvertimeHours: _approvedHours);
      if (mounted && request == _splitRequest) setState(() => _branches = _branchesOf(preview));
    } catch (_) {
      // The total below stays right; the branch lines keep their last figures.
    }
  }

  Future<void> _openPayment() async {
    setState(() => _paying = true);
    try {
      final repo = FinanceRepo();
      final clinic = _preview?['clinic']?.toString();
      _accounts = await repo.expenseAccounts(clinic: clinic);
      _categories = await repo.expenseCategories(isActive: true, clinic: clinic);
      _category ??= _categories.where((c) => RegExp('salar', caseSensitive: false).hasMatch(c.name)).firstOrNull?.id;
    } catch (e) {
      if (mounted) SnackbarService.showError(context, message: errorText(e));
    }
    if (mounted) setState(() {});
  }

  Future<void> _record() async {
    setState(() => _saving = true);
    try {
      await _repo.settle(widget.userId, {
        'from': FinanceRepo.day(_range.start),
        'to': FinanceRepo.day(_range.end),
        'approvedOvertimeHours': _approvedHours,
        'fromAccount': _account,
        'category': _category,
        if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
      });
      if (!mounted) return;
      SnackbarService.showSuccess(context, message: 'Salary recorded. It is waiting for approval.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) SnackbarService.showError(context, message: errorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = ((_preview?['days'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final incomplete = (_preview?['incompleteDays'] as num?) ?? 0;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ListView(
        padding: const EdgeInsets.all(16),
        shrinkWrap: true,
        children: [
          Text('Settle salary${widget.userName == null ? '' : ' — ${widget.userName}'}',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.date_range),
            label: Text('${shortDate.format(_range.start)} → ${shortDate.format(_range.end)}'),
            onPressed: () async {
              final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                  initialDateRange: _range);
              if (picked != null) {
                _range = picked;
                _paying = false;
                _load();
              }
            },
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red))
          else ...[
            if (days.isEmpty) const Text('No attendance in this period.'),
            ...days.map((day) {
              final checkIn = DateTime.tryParse('${day['checkIn']}')?.toLocal();
              final checkOut = DateTime.tryParse('${day['checkOut']}')?.toLocal();
              final settled = day['settled'] == true;
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                enabled: !settled,
                title: Text('${day['date']}  ${_hm(checkIn)} → ${_hm(checkOut)}'),
                subtitle: Text(day['incomplete'] == true
                    ? '${day['branchName']} · No check-out'
                    : '${day['branchName']} · ${_hours(_n(day['hours']))}'
                        '${_n(day['overtimeHours']) > 0 ? ' · overtime ${_hours(_n(day['overtimeHours']))}' : ''}'
                        ' · break ${_n(day['breakMinutes']).round()} min'),
                trailing: settled ? const Text('Paid') : null,
              );
            }),
            if (incomplete > 0)
              Text('$incomplete day(s) have no check-out. Fix them before settling.',
                  style: const TextStyle(color: Colors.red)),
            const Divider(height: 24),
            _line('Regular hours', _hours(_n(_salary['regularHours']))),
            _line('Calculated overtime', _hours(_calcOvertime)),
            _line('Base pay', formatMoney(_n(_salary['baseAmount']))),
            _line('Calculated salary', formatMoney(_n(_salary['total'])), strong: true),
            if (_branches.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(_paying ? 'By branch — one expense each' : 'By branch',
                  style: theme.textTheme.titleSmall),
              for (final part in _branches)
                _line(
                    '${part['branchName']} · ${_hours(_n(part['regularHours']))}'
                    '${_n(part['calculatedOvertimeHours']) > 0 ? ' + ${_hours(_n(part['approvedOvertimeHours']))} overtime' : ''}',
                    formatMoney(_n(part['total']))),
            ],
            const SizedBox(height: 12),
            if (!_paying)
              FilledButton(
                onPressed: incomplete > 0 || _n(_salary['total']) <= 0 ? null : _openPayment,
                child: const Text('Record payment'),
              )
            else ...[
              Text('Salary payment', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              TextFormField(
                  initialValue: widget.userName ?? '', enabled: false,
                  decoration: const InputDecoration(labelText: 'Paid to', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _categories.any((c) => c.id == _category) ? _category : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
                items: _categories
                    .where((c) => c.type != 'income')
                    .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                    .toList(),
                onChanged: (v) => setState(() => _category = v),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _accounts.any((a) => a.id == _account) ? _account : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Paid from', border: OutlineInputBorder()),
                items: _accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
                onChanged: (v) => setState(() => _account = v),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _approved,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) {
                  setState(() {});
                  _splitAgain();
                },
                decoration: InputDecoration(
                    labelText: 'Approved overtime (hours, max ${_calcOvertime.toStringAsFixed(2)})',
                    hintText: '$_calcOvertime',
                    border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              _line('Base amount', formatMoney(_n(_salary['baseAmount']))),
              _line('Overtime amount', formatMoney(_overtimeAmount)),
              _line('Total', formatMoney(_total), strong: true),
              const SizedBox(height: 8),
              TextField(
                controller: _note,
                maxLength: 500,
                decoration: const InputDecoration(
                    labelText: 'Extra note (optional)',
                    helperText: 'The days and hours are added to the expense note for you.',
                    border: OutlineInputBorder()),
              ),
              FilledButton(
                onPressed: _saving || _account == null || _category == null || _total <= 0 ? null : _record,
                child: Text(_saving
                    ? 'Saving…'
                    : _branches.length > 1
                        ? 'Create ${_branches.length} salary expenses'
                        : 'Create salary expense'),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _line(String label, String value, {bool strong = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(label)),
            const SizedBox(width: 8),
            Text(value, style: TextStyle(fontWeight: strong ? FontWeight.w700 : FontWeight.w500)),
          ],
        ),
      );
}
