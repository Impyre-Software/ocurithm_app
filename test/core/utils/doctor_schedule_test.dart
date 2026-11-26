import 'package:flutter_test/flutter_test.dart';
import 'package:ocurithm/core/utils/booking_calendar/src/core/booking_controller.dart';
import 'package:ocurithm/core/utils/booking_calendar/src/model/booking_service.dart';
import 'package:ocurithm/core/utils/doctor_schedule.dart';
import 'package:ocurithm/core/utils/egypt_locations.dart';
import 'package:ocurithm/modules/Branch/data/model/branches_model.dart';
import 'package:ocurithm/modules/Doctor/data/model/doctor_model.dart';
import 'package:ocurithm/modules/Patient/data/model/patients_model.dart';
import 'package:flutter/material.dart';

/// Cycle 5: weekly shifts, slots per shift and the two-rooms rule. Mirrors the
/// API's doctor-shifts / slot-rule specs.
void main() {
  final smouha = Branch(
    id: 'smouha',
    name: 'Smouha',
    openTime: '08:00',
    closeTime: '22:00',
    workDays: ['Saturday', 'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday'],
  );
  final miami = Branch(id: 'miami', name: 'Miami', openTime: '08:00', closeTime: '22:00');

  BranchElement entry(Branch b, String from, String to, List<String> days) => BranchElement(
        branch: b,
        availableFrom: from,
        availableTo: to,
        availableDays: days,
        id: null,
        branchId: null,
      );

  final doctor = Doctor(branches: [
    entry(smouha, '17:00', '21:00', ['sunday']),
    entry(smouha, '09:00', '11:00', ['Sunday', 'tuesday']),
    entry(miami, '12:00', '14:00', ['sunday']),
  ]);

  group('schedule', () {
    test('several entries of a branch read as one day, sorted', () {
      final shifts = shiftsOn(doctor.branches, 'smouha', 'SUNDAY');
      expect(shifts.map((s) => s.toString()), ['09:00–11:00', '17:00–21:00']);
    });

    test('bookable ranges follow the shifts; branch closed days have none', () {
      final sunday = DateTime(2026, 1, 4); // a Sunday
      final ranges = bookableRanges(doctor: doctor, branch: smouha, date: sunday);
      expect(ranges.map((r) => '${r.start.hour}:${r.start.minute}-${r.end.hour}'), ['9:0-11', '17:0-21']);
      final friday = DateTime(2026, 1, 2);
      expect(bookableRanges(doctor: doctor, branch: smouha, date: friday), isEmpty);
    });

    test('days without shifts are the calendar holidays', () {
      expect(daysWithoutShifts(doctor, 'smouha', branch: smouha),
          ['saturday', 'monday', 'wednesday', 'thursday', 'friday']);
    });

    test('validation: overlap with another branch, branch hours, closed day', () {
      final week = {for (final d in kWeekDays) d: <ShiftTime>[]};
      week['sunday'] = [ShiftTime('12:00', '18:00')];
      week['monday'] = [ShiftTime('07:00', '10:00')];
      week['friday'] = [ShiftTime('10:00', '12:00')];
      final errors = validateWeek(week, smouha, otherBranchShifts(doctor.branches, 'smouha'));
      expect(errors['sunday'], ['12:00–18:00 overlaps 12:00–14:00 at Miami']);
      expect(errors['monday'], ['07:00–10:00 is outside the branch hours (08:00–22:00)']);
      expect(errors['friday'], ['Smouha is closed on Friday']);
    });
  });

  group('slot rule (two rooms)', () {
    final at = (int h, [int m = 0]) => DateTime(2026, 1, 4, h, m);
    ({DateTime start, DateTime end, bool hasAssistant}) booked(int h, int min, bool a) =>
        (start: at(h), end: at(h).add(Duration(minutes: min)), hasAssistant: a);

    test('one overlapping with an assistant → shared', () {
      expect(
          evaluateSlot(start: at(10), end: at(10, 20), hasAssistant: false, booked: [booked(10, 20, true)]),
          SlotVerdict.shared);
    });
    test('neither has an assistant → refused', () {
      expect(
          evaluateSlot(start: at(10), end: at(10, 20), hasAssistant: false, booked: [booked(10, 20, false)]),
          SlotVerdict.needsAssistant);
    });
    test('two already → full', () {
      expect(
          evaluateSlot(
              start: at(10), end: at(10, 20), hasAssistant: true, booked: [booked(10, 20, true), booked(10, 20, false)]),
          SlotVerdict.full);
    });
  });

  test('controller builds slots per shift, ending within it, with a 2nd room', () {
    final service = BookingService(
      serviceName: 'x',
      serviceDuration: 20,
      bookingStart: DateTime(2026, 1, 4, 8),
      bookingEnd: DateTime(2026, 1, 4, 22),
      dayRanges: (date) => bookableRanges(doctor: doctor, branch: smouha, date: date),
    );
    final controller = BookingController(
      bookingService: service,
      branch: smouha,
      patient: Patient(),
      viewOnly: false,
    );
    controller.updateSelectedDate(DateTime(2026, 1, 4));
    controller.updateBookedSlots([
      {'Time': DateTimeRange(start: DateTime(2026, 1, 4, 9), end: DateTime(2026, 1, 4, 9, 20)), 'hasAssistant': true},
      {'Time': DateTimeRange(start: DateTime(2026, 1, 4, 9, 20), end: DateTime(2026, 1, 4, 9, 40)), 'hasAssistant': false},
    ]);
    final times = controller.allBookingSlots.map((d) => '${d.hour}:${d.minute.toString().padLeft(2, '0')}').toList();
    // 09:00 shared (one with an assistant), 09:20 taken (no assistant on either).
    expect(times.first, '9:00');
    expect(controller.isSlotShared(0), isTrue);
    expect(times.contains('9:20'), isFalse);
    expect(times.contains('10:40'), isTrue);
    expect(times.contains('11:00'), isFalse); // would end after the shift
    expect(times.contains('17:00'), isTrue);
    expect(times.last, '20:40');
  });

  test('address composes as "Area, Governorate"', () {
    expect(EgyptLocations.compose(governorate: 'Cairo', area: 'Nasr City'), 'Nasr City, Cairo');
    expect(EgyptLocations.compose(governorate: 'Alexandria', area: ''), '');
  });
}
