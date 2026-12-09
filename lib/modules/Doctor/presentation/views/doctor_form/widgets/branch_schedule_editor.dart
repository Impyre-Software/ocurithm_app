import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../../../core/utils/doctor_schedule.dart';
import '../../../../../../core/utils/snackbar_service.dart';
import '../../../../../../core/widgets/DropdownPackage.dart';
import '../../../../../Branch/data/model/branches_model.dart';
import '../../../../../Branch/presentation/manager/get_branches_cubit/get_branches_cubit.dart';
import '../../../../data/model/doctor_model.dart';
import '../../../../data/repos/doctor_repo_impl.dart';

/// A doctor's weekly schedule at one branch (cycle 5 items 6 and 8): seven days,
/// Saturday → Friday, each with up to 4 shifts. Saves the whole week; when future
/// appointments fall outside it the API asks to confirm, listing them.
/// Pops `true` when saved.
class BranchScheduleEditor extends StatefulWidget {
  const BranchScheduleEditor({
    super.key,
    required this.doctorId,
    required this.clinicId,
    required this.entries,
    this.branchId,
  });

  final String doctorId;
  final String clinicId;
  final List<BranchElement> entries;

  /// Edit this branch; null to add a branch.
  final String? branchId;

  @override
  State<BranchScheduleEditor> createState() => _BranchScheduleEditorState();
}

class _BranchScheduleEditorState extends State<BranchScheduleEditor> {
  final _repo = DoctorRepoImpl();
  Branch? _branch;
  late Map<String, List<ShiftTime>> _week;
  bool _saving = false;
  bool _submitted = false;

  bool get _isEdit => widget.branchId != null;

  @override
  void initState() {
    super.initState();
    _week = {for (final d in kWeekDays) d: <ShiftTime>[]};
    if (_isEdit) {
      final current = groupByBranch(widget.entries)
          .where((s) => s.branchId == widget.branchId)
          .toList();
      if (current.isNotEmpty) {
        _branch = current.first.branch;
        for (final d in kWeekDays) {
          _week[d] = current.first.week[d]!.map((s) => s.copy()).toList();
        }
      }
    } else {
      context.read<GetBranchesCubit>().add(SetClinicFilterEvent(widget.clinicId));
    }
  }

  List<String> get _workDays =>
      (_branch?.workDays ?? const []).map(normalizeDay).toList();

  bool _isWorkDay(String day) => _workDays.isEmpty || _workDays.contains(day);

  String get _open => normalizeTime(_branch?.openTime ?? '09:00');
  String get _close => normalizeTime(_branch?.closeTime ?? '17:00');

  Future<void> _pickTime(ShiftTime shift, bool from) async {
    final current = toMinutes(from ? shift.from : shift.to) ?? 9 * 60;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null) return;
    setState(() {
      final value = fromMinutes(picked.hour * 60 + picked.minute);
      if (from) {
        shift.from = value;
      } else {
        shift.to = value;
      }
    });
  }

  Future<void> _copyDay(String from) async {
    final targets = <String>{};
    final options = kWeekDays.where((d) => d != from && _isWorkDay(d)).toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text("Copy ${dayLabel(from)}'s shifts to"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final d in options)
                CheckboxListTile(
                  dense: true,
                  value: targets.contains(d),
                  title: Text(dayLabel(d)),
                  onChanged: (v) => setLocal(() => v == true ? targets.add(d) : targets.remove(d)),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => setLocal(() => targets.addAll(options)), child: const Text('All')),
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Copy')),
          ],
        ),
      ),
    );
    if (ok != true || targets.isEmpty) return;
    setState(() {
      for (final d in targets) {
        _week[d] = _week[from]!.map((s) => s.copy()).toList();
      }
    });
  }

  void _fillFromBranchHours() {
    setState(() {
      for (final d in kWeekDays) {
        _week[d] = _isWorkDay(d) ? [ShiftTime(_open, _close)] : [];
      }
    });
  }

  Future<void> _save({bool confirm = false}) async {
    setState(() => _submitted = true);
    final others = otherBranchShifts(widget.entries, _branch?.id);
    final errors = validateWeek(_week, _branch, others);
    final shifts = weekToShifts(_week);
    if (_branch?.id == null || errors.isNotEmpty || shifts.isEmpty) return;

    setState(() => _saving = true);
    final result = await _repo.setBranchSchedule(
      doctorId: widget.doctorId,
      branchId: _branch!.id!,
      shifts: shifts,
      confirm: confirm,
    );
    if (!mounted) return;
    setState(() => _saving = false);

    if (result.ok) {
      Navigator.pop(context, true);
      return;
    }
    if (result.outsideCount != null) {
      final go = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Appointments outside the new schedule'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${result.outsideCount} future appointment${result.outsideCount == 1 ? '' : 's'} '
                    'at ${_branch?.name} fall outside it. They stay booked; reschedule them if needed.'),
                const SizedBox(height: 8),
                for (final a in result.outside)
                  Text('• ${DateFormat('EEE d MMM, HH:mm').format(a.datetime)}${a.patient != null ? ' — ${a.patient}' : ''}',
                      style: const TextStyle(fontSize: 13)),
                if (result.outsideCount! > result.outside.length)
                  Text('and ${result.outsideCount! - result.outside.length} more',
                      style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save anyway')),
          ],
        ),
      );
      if (go == true) await _save(confirm: true);
      return;
    }
    SnackbarService.showError(context, message: result.error ?? 'The schedule could not be saved');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final others = otherBranchShifts(widget.entries, _branch?.id);
    final errors = validateWeek(_week, _branch, others);
    final assigned = groupByBranch(widget.entries).map((s) => s.branchId).toSet();

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Schedule · ${_branch?.name ?? ''}' : 'Add branch'),
        actions: [
          if (_branch != null)
            TextButton(onPressed: _fillFromBranchHours, child: const Text('Branch hours')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!_isEdit)
            BlocBuilder<GetBranchesCubit, GetBranchesState>(
              builder: (context, state) {
                final branches = (state.branches?.branches ?? const <Branch>[])
                    .where((b) => !assigned.contains(b.id))
                    .toList();
                return DropdownItem<Branch>(
                  radius: 30,
                  isShadow: false,
                  border: theme.primaryColor,
                  iconData: Icon(Icons.arrow_drop_down_circle, color: theme.primaryColor),
                  items: branches,
                  isValid: !_submitted || _branch != null,
                  validateText: 'Choose a branch',
                  selectedValue: _branch?.name,
                  hintText: 'Select Branch',
                  itemAsString: (item) => item.name.toString(),
                  onItemSelected: (item) => setState(() {
                    _branch = item;
                    _week = {for (final d in kWeekDays) d: <ShiftTime>[]};
                  }),
                  isLoading: false,
                );
              },
            ),
          if (_branch != null) ...[
            const SizedBox(height: 8),
            Text('${_branch!.name} is open $_open–$_close. Up to $kMaxShiftsPerDay shifts a day; '
                "shifts can't overlap, here or at the doctor's other branches.",
                style: TextStyle(fontSize: 12, color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7))),
            const SizedBox(height: 8),
            for (final day in kWeekDays) _dayCard(day, errors[day] ?? const [], others, theme),
          ],
          if (_submitted && weekToShifts(_week).isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Add at least one shift.', style: TextStyle(color: Colors.red)),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving || _branch == null ? null : () => _save(),
            child: _saving
                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_isEdit ? 'Save schedule' : 'Add branch'),
          ),
        ],
      ),
    );
  }

  Widget _dayCard(String day, List<String> dayErrors, List<OtherShift> others, ThemeData theme) {
    final shifts = _week[day]!;
    final workDay = _isWorkDay(day);
    final elsewhere = others.where((o) => o.day == day).toList();
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Checkbox(
                  value: shifts.isNotEmpty,
                  onChanged: workDay
                      ? (v) => setState(() => _week[day] = v == true ? [ShiftTime(_open, _close)] : [])
                      : null,
                ),
                Expanded(
                  child: Text(dayLabel(day), style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                if (workDay) ...[
                  IconButton(
                    tooltip: 'Add shift',
                    icon: const Icon(Icons.add),
                    onPressed: shifts.length >= kMaxShiftsPerDay
                        ? null
                        : () => setState(() => shifts.add(
                            shifts.isEmpty ? ShiftTime(_open, _close) : ShiftTime(shifts.last.to, _close))),
                  ),
                  IconButton(
                    tooltip: 'Copy to…',
                    icon: const Icon(Icons.copy_all_outlined),
                    onPressed: shifts.isEmpty ? null : () => _copyDay(day),
                  ),
                ],
              ],
            ),
            if (!workDay)
              const Padding(padding: EdgeInsets.only(left: 12), child: Text('Branch closed')),
            for (var i = 0; i < shifts.length; i++)
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 2),
                child: Row(
                  children: [
                    OutlinedButton(onPressed: () => _pickTime(shifts[i], true), child: Text(shifts[i].from)),
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('to')),
                    OutlinedButton(onPressed: () => _pickTime(shifts[i], false), child: Text(shifts[i].to)),
                    IconButton(
                      tooltip: 'Remove shift',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(() => shifts.removeAt(i)),
                    ),
                  ],
                ),
              ),
            if (elsewhere.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 4),
                child: Text(
                  'Busy elsewhere: ${elsewhere.map((o) => '${o.from}–${o.to} at ${o.branchName ?? 'another branch'}').join(', ')}',
                  style: TextStyle(fontSize: 12, color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.6)),
                ),
              ),
            for (final e in dayErrors)
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 2),
                child: Text(e, style: const TextStyle(fontSize: 12, color: Colors.red)),
              ),
          ],
        ),
      ),
    );
  }
}
