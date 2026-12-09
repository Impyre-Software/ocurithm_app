/// Doctor shifts and the slot rule (cycle 5 items 2 and 6–8). Mirrors the API's
/// `doctor-shifts.util.ts` / `slot-rule.util.ts` and the web's
/// `lib/doctorSchedule.ts`; keep them in step.
///
/// Storage: `doctor.branches[]` holds `{ branch, availableFrom, availableTo,
/// availableDays }`. One entry is one shift time on a set of days, and a branch
/// may have several entries; its weekly schedule is all of them.
library;

import 'package:flutter/material.dart';

import '../../modules/Branch/data/model/branches_model.dart';
import '../../modules/Doctor/data/model/doctor_model.dart';

/// Saturday → Friday, the week as the clinics read it.
const List<String> kWeekDays = [
  'saturday',
  'sunday',
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
];

const int kMaxShiftsPerDay = 4;

String normalizeDay(String day) => day.trim().toLowerCase();

String dayLabel(String day) {
  final d = normalizeDay(day);
  return d.isEmpty ? d : d[0].toUpperCase() + d.substring(1);
}

/// `HH:mm` → minutes; null when malformed.
int? toMinutes(String? value) {
  final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch((value ?? '').trim());
  if (match == null) return null;
  final h = int.parse(match.group(1)!);
  final m = int.parse(match.group(2)!);
  if (h > 23 || m > 59) return null;
  return h * 60 + m;
}

String fromMinutes(int total) =>
    '${(total ~/ 60).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}';

String normalizeTime(String? value) {
  final m = toMinutes(value);
  return m == null ? (value ?? '') : fromMinutes(m);
}

class ShiftTime {
  ShiftTime(this.from, this.to);
  String from;
  String to;

  ShiftTime copy() => ShiftTime(from, to);

  @override
  String toString() => '$from–$to';
}

String? branchIdOf(BranchElement entry) => entry.branch?.id;

/// One branch's weekly schedule.
class BranchSchedule {
  BranchSchedule(this.branchId, this.branch)
      : week = {for (final d in kWeekDays) d: <ShiftTime>[]};
  final String branchId;
  final Branch? branch;
  final Map<String, List<ShiftTime>> week;

  int get shiftCount => week.values.fold(0, (sum, s) => sum + s.length);
}

/// The doctor's entries, one schedule per branch, in their first-seen order.
List<BranchSchedule> groupByBranch(List<BranchElement>? entries) {
  final map = <String, BranchSchedule>{};
  for (final entry in entries ?? const <BranchElement>[]) {
    final id = branchIdOf(entry);
    if (id == null) continue;
    final schedule = map.putIfAbsent(id, () => BranchSchedule(id, entry.branch));
    for (final day in entry.availableDays) {
      final list = schedule.week[normalizeDay(day)];
      if (list == null) continue;
      list.add(ShiftTime(
        normalizeTime(entry.availableFrom),
        normalizeTime(entry.availableTo),
      ));
    }
  }
  for (final schedule in map.values) {
    for (final list in schedule.week.values) {
      list.sort((a, b) => (toMinutes(a.from) ?? 0).compareTo(toMinutes(b.from) ?? 0));
    }
  }
  return map.values.toList();
}

/// Shifts of one branch on one weekday, sorted by start.
List<ShiftTime> shiftsOn(List<BranchElement>? entries, String? branchId, String day) {
  if (branchId == null) return const [];
  for (final schedule in groupByBranch(entries)) {
    if (schedule.branchId == branchId) {
      return schedule.week[normalizeDay(day)] ?? const [];
    }
  }
  return const [];
}

/// The weekday name of [date] (`monday`…).
String weekdayName(DateTime date) =>
    const ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'][date.weekday - 1];

/// The doctor's bookable ranges at a branch on [date]: each shift, cut to the
/// branch's hours. Empty when the doctor doesn't work there that day or the
/// branch is closed.
List<DateTimeRange> bookableRanges({
  required Doctor? doctor,
  required Branch? branch,
  required DateTime date,
}) {
  final day = weekdayName(date);
  final workDays = (branch?.workDays ?? const []).map(normalizeDay).toList();
  if (workDays.isNotEmpty && !workDays.contains(day)) return const [];
  final open = toMinutes(branch?.openTime) ?? 0;
  final close = toMinutes(branch?.closeTime) ?? 24 * 60;
  final base = DateTime(date.year, date.month, date.day);
  final ranges = <DateTimeRange>[];
  for (final shift in shiftsOn(doctor?.branches, branch?.id, day)) {
    final from = (toMinutes(shift.from) ?? 0).clamp(open, close);
    final to = (toMinutes(shift.to) ?? 0).clamp(open, close);
    if (to <= from) continue;
    ranges.add(DateTimeRange(
      start: base.add(Duration(minutes: from)),
      end: base.add(Duration(minutes: to)),
    ));
  }
  return ranges;
}

/// Weekdays without any shift at the branch, or when the branch is closed
/// (the calendar's holidays).
List<String> daysWithoutShifts(Doctor? doctor, String? branchId, {Branch? branch}) {
  final schedule = groupByBranch(doctor?.branches)
      .where((s) => s.branchId == branchId)
      .toList();
  if (schedule.isEmpty) return List.of(kWeekDays);
  final workDays = (branch?.workDays ?? const []).map(normalizeDay).toList();
  return kWeekDays
      .where((d) =>
          schedule.first.week[d]!.isEmpty ||
          (workDays.isNotEmpty && !workDays.contains(d)))
      .toList();
}

class OtherShift {
  OtherShift(this.day, this.from, this.to, this.branchName);
  final String day;
  final String from;
  final String to;
  final String? branchName;
}

/// The doctor's shifts at branches other than [branchId], with branch names.
List<OtherShift> otherBranchShifts(List<BranchElement>? entries, String? branchId) {
  final result = <OtherShift>[];
  for (final schedule in groupByBranch(entries)) {
    if (schedule.branchId == branchId) continue;
    for (final day in kWeekDays) {
      for (final s in schedule.week[day]!) {
        result.add(OtherShift(day, s.from, s.to, schedule.branch?.name));
      }
    }
  }
  return result;
}

/// The API's rules, for live checks in the editor. Errors per day.
Map<String, List<String>> validateWeek(
  Map<String, List<ShiftTime>> week,
  Branch? branch,
  List<OtherShift> others,
) {
  final errors = <String, List<String>>{};
  void add(String day, String message) => (errors[day] ??= []).add(message);
  final workDays = (branch?.workDays ?? const []).map(normalizeDay).toList();
  final open = toMinutes(branch?.openTime);
  final close = toMinutes(branch?.closeTime);

  for (final day in kWeekDays) {
    final shifts = week[day] ?? const <ShiftTime>[];
    if (shifts.isEmpty) continue;
    if (workDays.isNotEmpty && !workDays.contains(day)) {
      add(day, '${branch?.name ?? 'The branch'} is closed on ${dayLabel(day)}');
      continue;
    }
    if (shifts.length > kMaxShiftsPerDay) {
      add(day, 'At most $kMaxShiftsPerDay shifts a day');
    }
    final valid = <List<int>>[];
    for (final s in shifts) {
      final from = toMinutes(s.from);
      final to = toMinutes(s.to);
      if (from == null || to == null) {
        add(day, 'Enter both times');
        continue;
      }
      if (from >= to) {
        add(day, '$s must end after it starts');
        continue;
      }
      if (open != null && close != null && (from < open || to > close)) {
        add(day, '$s is outside the branch hours (${fromMinutes(open)}–${fromMinutes(close)})');
      }
      valid.add([from, to]);
      for (final o in others) {
        if (o.day != day) continue;
        final of = toMinutes(o.from) ?? 0;
        final ot = toMinutes(o.to) ?? 0;
        if (of < to && ot > from) {
          add(day, '$s overlaps ${o.from}–${o.to} at ${o.branchName ?? 'another branch'}');
          break;
        }
      }
    }
    valid.sort((a, b) => a[0].compareTo(b[0]));
    for (var i = 1; i < valid.length; i++) {
      if (valid[i][0] < valid[i - 1][1]) {
        add(day, '${fromMinutes(valid[i - 1][0])}–${fromMinutes(valid[i - 1][1])} and '
            '${fromMinutes(valid[i][0])}–${fromMinutes(valid[i][1])} overlap');
      }
    }
  }
  return errors;
}

List<Map<String, String>> weekToShifts(Map<String, List<ShiftTime>> week) => [
      for (final day in kWeekDays)
        for (final s in week[day] ?? const <ShiftTime>[])
          {'day': day, 'from': s.from, 'to': s.to},
    ];

// ---------------------------------------------------------------------------
// The slot rule ("two rooms")
// ---------------------------------------------------------------------------

enum SlotVerdict { free, shared, needsAssistant, full }

/// A primary doctor's time is free when none of their own (primary) appointments
/// overlap it, or exactly one does and that one or the new one has an assistant.
SlotVerdict evaluateSlot({
  required DateTime start,
  required DateTime end,
  required bool hasAssistant,
  required List<({DateTime start, DateTime end, bool hasAssistant})> booked,
}) {
  final overlapping = booked
      .where((b) => start.isBefore(b.end) && b.start.isBefore(end))
      .toList();
  if (overlapping.isEmpty) return SlotVerdict.free;
  if (overlapping.length == 1) {
    return (overlapping.first.hasAssistant || hasAssistant)
        ? SlotVerdict.shared
        : SlotVerdict.needsAssistant;
  }
  return SlotVerdict.full;
}
