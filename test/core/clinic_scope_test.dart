import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocurithm/core/Network/shared.dart';
import 'package:ocurithm/core/api/clinic_scope.dart';
import 'package:ocurithm/core/utils/capability_keys.dart';
import 'package:ocurithm/modules/Finance/data/finance_models.dart';
import 'package:ocurithm/modules/Finance/presentation/clinic_scoped.dart';
import 'package:shared_preferences/shared_preferences.dart';

RequestOptions _send(String method, {Map<String, dynamic>? headers}) {
  final options = RequestOptions(path: 'expenses', method: method, headers: headers);
  ClinicScopeInterceptor().onRequest(options, RequestInterceptorHandler());
  return options;
}

void main() {
  group('ClinicScopeInterceptor', () {
    final screen = Object();
    tearDown(() => ClinicScope.leave(screen));

    test('adds nothing outside a scoped screen', () {
      final options = _send('GET');
      expect(options.headers.containsKey(ClinicScope.header), isFalse);
      expect(options.queryParameters, isEmpty);
    });

    test('names the active clinic, and filters reads by it', () {
      ClinicScope.enter(screen, 'clinic-a');
      expect(_send('GET').queryParameters['clinic'], 'clinic-a');
      final post = _send('POST');
      expect(post.headers[ClinicScope.header], 'clinic-a');
      expect(post.queryParameters, isEmpty);
    });

    test('a clinic given for one call wins', () {
      ClinicScope.enter(screen, 'clinic-a');
      final options = _send('GET', headers: {ClinicScope.header: 'clinic-b'});
      expect(options.queryParameters['clinic'], 'clinic-b');
    });
  });

  testWidgets('ClinicScoped leaves other users\' screens alone', (tester) async {
    SharedPreferences.setMockInitialValues({
      'capabilities': <String>['showExpenses'],
    });
    await CacheHelper.init();
    await tester.pumpWidget(const MaterialApp(
        home: ClinicScoped(title: 'Expenses', child: Text('the screen'))));
    expect(find.text('the screen'), findsOneWidget);
    expect(find.byType(ClinicField), findsNothing);
    expect(ClinicScope.active, isNull);
  });

  testWidgets('a super admin with no clinic is asked first', (tester) async {
    SharedPreferences.setMockInitialValues({
      'capabilities': <String>[CapabilityKeys.manageCapability],
    });
    await CacheHelper.init();
    ClinicField.load = () async => const [Option('clinic-a', 'Clinic A')];
    var built = false;
    await tester.pumpWidget(ScreenUtilInit(
        minTextAdapt: true,
        builder: (_, __) => MaterialApp(
            home: ClinicScoped(
                title: 'Expenses',
                child: Builder(builder: (_) {
                  built = true;
                  return const Text('the screen');
                })))));
    await tester.pump();
    expect(find.text('Choose a clinic to continue.'), findsOneWidget);
    expect(built, isFalse);
    expect(ClinicScope.active, isNull);

    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clinic A').last);
    await tester.pumpAndSettle();
    expect(built, isTrue);
    expect(ClinicScope.active, 'clinic-a');

    await tester.pumpWidget(const SizedBox());
    expect(ClinicScope.active, isNull);
  });
}
