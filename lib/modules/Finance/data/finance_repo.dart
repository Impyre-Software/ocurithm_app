import '../../../core/api/api_constants.dart';
import '../../../core/api/api_handler.dart';
import '../../../core/api/clinic_scope.dart';
import 'finance_models.dart';

/// Cycle 4 endpoints: employees, payees, pay rates, expenses and categories,
/// appointment sources, settlements and the branch money reports. One small repo
/// like `BillingRepo`: these screens share models and pickers.
class FinanceRepo {
  FinanceRepo({ApiHandler? apiHandler}) : _api = apiHandler ?? ApiHandler();

  final ApiHandler _api;

  T _unwrap<T>(dynamic result, String fallback) {
    if (result.success == true && result.data != null) return result.data as T;
    throw Exception(result.message ?? fallback);
  }

  Future<T> _get<T>(String path, T Function(dynamic json) parse, String fallback,
      {Map<String, dynamic>? query, String? clinic}) async {
    final result = await _api.get<T>(path,
        queryParameters: query == null ? null : _clean(query),
        options: ClinicScope.options(clinic),
        fromJson: parse);
    return _unwrap(result, fallback);
  }

  Future<T> _post<T>(String path, dynamic body, T Function(dynamic json) parse,
      String fallback) async {
    final result = await _api.post<T>(path, data: body, fromJson: parse);
    return _unwrap(result, fallback);
  }

  Future<T> _put<T>(String path, dynamic body, T Function(dynamic json) parse,
      String fallback) async {
    final result = await _api.put<T>(path, data: body, fromJson: parse);
    return _unwrap(result, fallback);
  }

  Future<void> _delete(String path, String fallback) async {
    final result = await _api.delete<dynamic>(path, fromJson: (json) => json ?? true);
    _unwrap<dynamic>(result, fallback);
  }

  static Map<String, dynamic> _clean(Map<String, dynamic> query) =>
      Map.of(query)..removeWhere((_, value) => value == null || value == '');

  /// `YYYY-MM-DD` in local time, as the reports and filters take it.
  static String day(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  // ---------------------------------------------------------------- lookups

  Future<List<Option>> clinics() => _get(
        ApiConstants.clinics,
        (json) => fList(json, 'clinics')
            .map((x) => Option(fId(x) ?? '', x['name']?.toString() ?? ''))
            .toList(),
        'Could not load clinics',
        query: {'pagination': 'false'},
      );

  /// A branch's `subtitle` is its clinic id.
  Future<List<Option>> branches({String? clinic}) => _get(
        ApiConstants.branches,
        (json) => fList(json, 'branches')
            .map((x) => Option(fId(x) ?? '', x['name']?.toString() ?? '',
                subtitle: fId(x['clinic'])))
            .toList(),
        'Could not load branches',
        query: {'pagination': 'false', 'clinic': clinic},
        clinic: clinic,
      );

  // ---------------------------------------------------------------- employees

  Future<({List<Employee> items, int totalPages})> employees(
          {int page = 1, String? search, String? branch, bool? isActive}) =>
      _get(
        'employees',
        (json) => (
          items: fList(json, 'employees').map(Employee.fromJson).toList(),
          totalPages: ((json is Map ? json['totalPages'] : null) as num?)?.toInt() ?? 1,
        ),
        'Could not load employees',
        query: {
          'page': page,
          'limit': 20,
          'search': search,
          'branch': branch,
          'isActive': isActive?.toString(),
        },
      );

  Future<void> saveEmployee(Map<String, dynamic> body, {String? id}) => id == null
      ? _post('employees', body, (json) => json ?? true, 'Could not add the employee')
      : _put('employees/$id', body, (json) => json ?? true, 'Could not save the employee');

  Future<void> deleteEmployee(String id) =>
      _delete('employees/$id', 'Could not delete the employee');

  Future<List<Payee>> payees({String? search}) => _get(
        'payees',
        (json) => fList(json, 'payees').map(Payee.fromJson).toList(),
        'Could not load people',
        query: {'search': search, 'limit': 100},
      );

  /// A user's pay rates; refused (throws) for anyone who doesn't manage that user.
  Future<PayRates> payRates(String userId) => _get(
      'users/$userId/pay-rates', (json) => PayRates.fromJson(fMap(json)), 'Could not load pay rates');

  Future<void> savePayRates(String userId, PayRates rates) => _put('users/$userId/pay-rates',
      rates.toJson(), (json) => json ?? true, 'Could not save the pay rates');

  // ---------------------------------------------------------------- expenses

  Future<List<ExpenseCategory>> expenseCategories(
          {String? type, bool? isActive, String? clinic}) =>
      _get(
        'expense-categories',
        (json) => fList(json, 'categories').map(ExpenseCategory.fromJson).toList(),
        'Could not load expense categories',
        query: {'type': type, 'isActive': isActive?.toString()},
        clinic: clinic,
      );

  Future<void> saveExpenseCategory(Map<String, dynamic> body, {String? id}) => id == null
      ? _post('expense-categories', body, (json) => json ?? true, 'Could not add the category')
      : _put('expense-categories/$id', body, (json) => json ?? true,
          'Could not save the category');

  Future<void> deleteExpenseCategory(String id) =>
      _delete('expense-categories/$id', 'Could not delete the category');

  Future<ExpensesPage> expenses({
    int page = 1,
    String? status,
    String? branch,
    String? category,
    String? type,
    String? search,
    DateTime? from,
    DateTime? to,
  }) =>
      _get(
        'expenses',
        (json) => ExpensesPage.fromJson(fMap(json)),
        'Could not load expenses',
        query: {
          'page': page,
          'limit': 20,
          'status': status,
          'branch': branch,
          'category': category,
          'type': type,
          'search': search,
          'from': from == null ? null : day(from),
          'to': to == null ? null : day(to),
        },
      );

  Future<Expense> expense(String id) =>
      _get('expenses/$id', (json) => Expense.fromJson(fMap(json)), 'Could not load the expense');

  /// Accounts an expense can be paid from (front desk included).
  Future<List<Option>> expenseAccounts({String? clinic}) => _get(
        'expenses/accounts',
        (json) => fList(json, 'accounts')
            .map((x) => Option(fId(x) ?? '', x['name']?.toString() ?? '',
                subtitle: x['accountType']?.toString()))
            .toList(),
        'Could not load accounts',
        clinic: clinic,
      );

  Future<Expense> saveExpense(Map<String, dynamic> body, {String? id}) => id == null
      ? _post('expenses', body, (json) => Expense.fromJson(fMap(json)),
          'Could not record the expense')
      : _put('expenses/$id', body, (json) => Expense.fromJson(fMap(json)),
          'Could not save the expense');

  Future<Expense> approveExpense(String id) => _post('expenses/$id/approve', const {},
      (json) => Expense.fromJson(fMap(json)), 'Could not approve the expense');

  Future<Expense> rejectExpense(String id, String reason) => _post('expenses/$id/reject',
      {'reason': reason}, (json) => Expense.fromJson(fMap(json)), 'Could not reject the expense');

  Future<void> deleteExpense(String id) => _delete('expenses/$id', 'Could not delete the expense');

  /// Uploads one receipt and returns its storage key.
  Future<String> uploadReceipt(String path) async {
    final result = await _api.uploadFile<Map<String, dynamic>>(
      ApiConstants.storageUploadSingle('expense-attachment'),
      path,
      fromJson: (json) => fMap(json),
    );
    final key = result.data?['key']?.toString();
    if (result.success && key != null) return key;
    throw Exception(result.message ?? 'Could not upload the receipt');
  }

  // ---------------------------------------------------------------- sources

  Future<List<AppointmentSource>> sources({bool? isActive, String? clinic}) => _get(
        'appointment-sources',
        (json) => fList(json, 'sources').map(AppointmentSource.fromJson).toList(),
        'Could not load appointment sources',
        query: {'isActive': isActive?.toString()},
        clinic: clinic,
      );

  Future<void> saveSource(Map<String, dynamic> body, {String? id}) => id == null
      ? _post('appointment-sources', body, (json) => json ?? true, 'Could not add the source')
      : _put('appointment-sources/$id', body, (json) => json ?? true,
          'Could not save the source');

  Future<void> deleteSource(String id) =>
      _delete('appointment-sources/$id', 'Could not delete the source');

  Future<SettlementPreview> settlementPreview(
          {required String source, DateTime? from, DateTime? to, String? branch}) =>
      _get(
        'source-settlements/preview',
        (json) => SettlementPreview.fromJson(fMap(json)),
        'Could not load the visits to settle',
        query: {
          'source': source,
          'from': from == null ? null : day(from),
          'to': to == null ? null : day(to),
          'branch': branch,
        },
      );

  Future<Settlement> createSettlement(Map<String, dynamic> body) => _post('source-settlements',
      body, (json) => Settlement.fromJson(fMap(json)), 'Could not record the settlement');

  Future<({List<Settlement> items, int totalPages})> settlements(
          {int page = 1, String? source, String? status}) =>
      _get(
        'source-settlements',
        (json) => (
          items: fList(json, 'settlements').map(Settlement.fromJson).toList(),
          totalPages: ((json is Map ? json['totalPages'] : null) as num?)?.toInt() ?? 1,
        ),
        'Could not load settlements',
        query: {'page': page, 'limit': 20, 'source': source, 'status': status},
      );

  Future<Settlement> settlement(String id) => _get('source-settlements/$id',
      (json) => Settlement.fromJson(fMap(json)), 'Could not load the settlement');

  Future<Settlement> voidSettlement(String id, String reason) => _post(
      'source-settlements/$id/void',
      {'reason': reason},
      (json) => Settlement.fromJson(fMap(json)),
      'Could not void the settlement');

  // ---------------------------------------------------------------- reports

  Future<BranchCashReport> branchCash(
          {required DateTime from, required DateTime to, String? branch}) =>
      _get('accounting/branch-cash', (json) => BranchCashReport.fromJson(fMap(json)),
          'Could not load cash by branch',
          query: {'from': day(from), 'to': day(to), 'branch': branch});

  Future<BranchSummaryReport> branchSummary(
          {required DateTime from, required DateTime to, String? branch}) =>
      _get('accounting/branch-summary', (json) => BranchSummaryReport.fromJson(fMap(json)),
          'Could not load the branch summary',
          query: {'from': day(from), 'to': day(to), 'branch': branch});
}
