import 'package:dio/dio.dart';

/// The clinic a super admin is working in. The API reads the header only for
/// them; everyone else keeps the clinic in their token.
class ClinicScope {
  static const header = 'x-clinic-id';

  /// One entry per screen that scopes its requests; the last one wins.
  static final List<({Object owner, String clinic})> _scopes = [];

  static String? get active => _scopes.isEmpty ? null : _scopes.last.clinic;

  static void enter(Object owner, String clinic) {
    final index = _scopes.indexWhere((s) => identical(s.owner, owner));
    final scope = (owner: owner, clinic: clinic);
    if (index < 0) {
      _scopes.add(scope);
    } else {
      _scopes[index] = scope;
    }
  }

  static void leave(Object owner) =>
      _scopes.removeWhere((s) => identical(s.owner, owner));

  /// For one call that must run in a given clinic.
  static Options? options(String? clinic) =>
      clinic == null || clinic.isEmpty ? null : Options(headers: {header: clinic});
}

/// Names the active clinic on every call: the header scopes the API, and `clinic`
/// filters the lists that take it as a parameter.
class ClinicScopeInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final clinic = options.headers[ClinicScope.header] ?? ClinicScope.active;
    if (clinic != null) {
      options.headers[ClinicScope.header] = clinic;
      if (options.method.toUpperCase() == 'GET') {
        options.queryParameters = {'clinic': clinic, ...options.queryParameters};
      }
    }
    handler.next(options);
  }
}
