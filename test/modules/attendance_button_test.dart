import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocurithm/core/Network/shared.dart';
import 'package:ocurithm/core/utils/capability_keys.dart';
import 'package:ocurithm/modules/Finance/presentation/attendance_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, List<String> capabilities, String? userId) async {
  SharedPreferences.setMockInitialValues({'capabilities': capabilities});
  await CacheHelper.init();
  await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: AttendanceButton(userId: userId))));
}

void main() {
  testWidgets('shows for someone who manages attendance', (tester) async {
    await _pump(tester, [CapabilityKeys.manageAttendance], 'user-1');
    expect(find.byTooltip('Attendance'), findsOneWidget);
  });

  testWidgets('hidden without the capability', (tester) async {
    await _pump(tester, [], 'user-1');
    expect(find.byTooltip('Attendance'), findsNothing);
  });

  testWidgets('hidden for a record with no user account', (tester) async {
    await _pump(tester, [CapabilityKeys.manageAttendance], null);
    expect(find.byTooltip('Attendance'), findsNothing);
  });
}
