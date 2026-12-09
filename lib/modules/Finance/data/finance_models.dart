// Cycle 4 (accounting II): employees, pay rates, payees, expenses and their
// categories, appointment sources, settlements and branch money reports.
// Mirrors the API's responses and web's `types/accounting.ts`.

num fNum(dynamic value) => value is num ? value : num.tryParse('$value') ?? 0;

num? fNumOrNull(dynamic value) =>
    value == null ? null : (value is num ? value : num.tryParse('$value'));

String? fId(dynamic value) {
  if (value == null) return null;
  if (value is String) return value;
  if (value is Map) return (value['id'] ?? value['_id'])?.toString();
  return value.toString();
}

String? fName(dynamic value, [String key = 'name']) =>
    value is Map ? value[key]?.toString() : null;

DateTime? fDate(dynamic value) =>
    value == null ? null : DateTime.tryParse(value.toString())?.toLocal();

Map<String, dynamic> fMap(dynamic json) =>
    json is Map ? Map<String, dynamic>.from(json) : <String, dynamic>{};

/// `{x: [...]}` or a bare list, as list endpoints answer.
List<Map<String, dynamic>> fList(dynamic json, String key) {
  final list = json is List ? json : (json is Map ? json[key] : null);
  return ((list as List?) ?? []).map(fMap).toList();
}

/// An id and a name, for pickers.
class Option {
  const Option(this.id, this.name, {this.subtitle});

  final String id;
  final String name;
  final String? subtitle;
}

const Map<String, String> userTypeLabels = {
  'admin': 'Admin',
  'doctor': 'Doctor',
  'receptionist': 'Receptionist',
  'agent': 'Agent',
  'employee': 'Employee',
};

// ---------------------------------------------------------------------------
// Employees and pay rates (items 8–9)
// ---------------------------------------------------------------------------

class PayRates {
  const PayRates({this.hourlyRate, this.overtimeHourlyRate, this.dailyHours});

  final num? hourlyRate;
  final num? overtimeHourlyRate;
  final num? dailyHours;

  bool get isEmpty => hourlyRate == null && overtimeHourlyRate == null && dailyHours == null;

  factory PayRates.fromJson(Map<String, dynamic> json) => PayRates(
        hourlyRate: fNumOrNull(json['hourlyRate']),
        overtimeHourlyRate: fNumOrNull(json['overtimeHourlyRate']),
        dailyHours: fNumOrNull(json['dailyHours']),
      );

  /// Empty fields are sent as null, which clears them.
  Map<String, dynamic> toJson() => {
        'hourlyRate': hourlyRate,
        'overtimeHourlyRate': overtimeHourlyRate,
        'dailyHours': dailyHours,
      };
}

class Employee {
  Employee({
    required this.id,
    required this.name,
    this.jobTitle,
    this.phone,
    this.branchId,
    this.branchName,
    this.clinicId,
    required this.isActive,
    required this.rates,
  });

  final String id;
  final String name;
  final String? jobTitle;
  final String? phone;
  final String? branchId;
  final String? branchName;
  final String? clinicId;
  final bool isActive;
  final PayRates rates;

  factory Employee.fromJson(Map<String, dynamic> json) => Employee(
        id: fId(json) ?? '',
        name: json['name']?.toString() ?? '',
        jobTitle: json['jobTitle']?.toString(),
        phone: json['phone']?.toString(),
        branchId: fId(json['branch']),
        branchName: fName(json['branch']),
        clinicId: fId(json['clinic']),
        isActive: json['isActive'] != false,
        rates: PayRates.fromJson(json),
      );
}

class Payee {
  Payee({
    required this.id,
    required this.name,
    required this.userType,
    this.jobTitle,
    required this.isActive,
  });

  final String id;
  final String name;
  final String userType;
  final String? jobTitle;
  final bool isActive;

  String get description =>
      [userTypeLabels[userType] ?? userType, if (jobTitle != null && jobTitle!.isNotEmpty) jobTitle]
          .join(' · ');

  factory Payee.fromJson(Map<String, dynamic> json) => Payee(
        id: fId(json) ?? '',
        name: json['name']?.toString() ?? '',
        userType: json['userType']?.toString() ?? '',
        jobTitle: json['jobTitle']?.toString(),
        isActive: json['isActive'] != false,
      );
}

// ---------------------------------------------------------------------------
// Expenses (item 10)
// ---------------------------------------------------------------------------

const Map<String, String> expenseTypeLabels = {'oneTime': 'One-time', 'recurring': 'Recurring'};
const Map<String, String> expenseStatusLabels = {
  'pending': 'Pending approval',
  'approved': 'Approved',
  'rejected': 'Rejected',
};

class ExpenseCategory {
  ExpenseCategory({
    required this.id,
    required this.name,
    required this.type,
    this.description,
    required this.isActive,
  });

  final String id;
  final String name;
  final String type;
  final String? description;
  final bool isActive;

  factory ExpenseCategory.fromJson(Map<String, dynamic> json) => ExpenseCategory(
        id: fId(json) ?? '',
        name: json['name']?.toString() ?? '',
        type: json['type']?.toString() ?? 'oneTime',
        description: json['description']?.toString(),
        isActive: json['isActive'] != false,
      );
}

class ExpenseAttachment {
  const ExpenseAttachment(this.key, this.url);

  final String key;
  final String? url;
}

class ExpenseEntry {
  ExpenseEntry({
    required this.amount,
    this.note,
    this.createdAt,
    this.reversed = false,
    this.fromAccount,
    this.toAccount,
  });

  final num amount;
  final String? note;
  final DateTime? createdAt;
  final bool reversed;
  final String? fromAccount;
  final String? toAccount;

  factory ExpenseEntry.fromJson(Map<String, dynamic> json) => ExpenseEntry(
        amount: fNum(json['amount']),
        note: json['note']?.toString(),
        createdAt: fDate(json['createdAt']),
        reversed: json['reversedBy'] != null,
        fromAccount: fName(json['fromAccount']),
        toAccount: fName(json['toAccount']),
      );
}

class Expense {
  Expense({
    required this.id,
    required this.expenseNumber,
    this.categoryId,
    this.categoryName,
    required this.type,
    required this.amount,
    this.date,
    this.branchId,
    this.branchName,
    this.fromAccountId,
    this.fromAccountName,
    this.toAccountName,
    this.payeeId,
    this.payeeName,
    this.note,
    required this.attachments,
    required this.attachmentCount,
    required this.status,
    required this.autoApproved,
    this.approvedBy,
    this.approvedAt,
    this.rejectedBy,
    this.rejectedAt,
    this.rejectionReason,
    this.createdBy,
    this.createdAt,
    required this.entries,
  });

  final String id;
  final String expenseNumber;
  final String? categoryId;
  final String? categoryName;
  final String type;
  final num amount;
  final DateTime? date;
  final String? branchId;
  final String? branchName;
  final String? fromAccountId;
  final String? fromAccountName;
  final String? toAccountName;
  final String? payeeId;
  final String? payeeName;
  final String? note;
  final List<ExpenseAttachment> attachments;
  final int attachmentCount;
  final String status;
  final bool autoApproved;
  final String? approvedBy;
  final DateTime? approvedAt;
  final String? rejectedBy;
  final DateTime? rejectedAt;
  final String? rejectionReason;
  final String? createdBy;
  final DateTime? createdAt;
  final List<ExpenseEntry> entries;

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';

  factory Expense.fromJson(Map<String, dynamic> json) {
    final attachments = ((json['attachments'] as List?) ?? [])
        .map((x) => x is Map
            ? ExpenseAttachment(x['key']?.toString() ?? '', x['url']?.toString())
            : ExpenseAttachment(x.toString(), null))
        .toList();
    final payee = json['payee'];
    return Expense(
      id: fId(json) ?? '',
      expenseNumber: json['expenseNumber']?.toString() ?? '',
      categoryId: fId(json['category']),
      categoryName: fName(json['category']),
      type: json['type']?.toString() ?? 'oneTime',
      amount: fNum(json['amount']),
      date: fDate(json['date']),
      branchId: fId(json['branch']),
      branchName: fName(json['branch']),
      fromAccountId: fId(json['fromAccount']),
      fromAccountName: fName(json['fromAccount']),
      toAccountName: fName(json['toAccount']),
      payeeId: payee is Map ? payee['user']?.toString() : null,
      payeeName: payee is Map ? payee['name']?.toString() : null,
      note: json['note']?.toString(),
      attachments: attachments,
      attachmentCount: (json['attachmentCount'] as num?)?.toInt() ?? attachments.length,
      status: json['status']?.toString() ?? 'pending',
      autoApproved: json['autoApproved'] == true,
      approvedBy: fName(json['approvedBy']),
      approvedAt: fDate(json['approvedAt']),
      rejectedBy: fName(json['rejectedBy']),
      rejectedAt: fDate(json['rejectedAt']),
      rejectionReason: json['rejectionReason']?.toString(),
      createdBy: fName(json['createdBy']),
      createdAt: fDate(json['createdAt']),
      entries: fList(json['entries'], 'entries').map(ExpenseEntry.fromJson).toList(),
    );
  }
}

class ExpenseStatusTotal {
  const ExpenseStatusTotal(this.count, this.amount);

  final num count;
  final num amount;
}

class ExpenseCategoryTotal {
  const ExpenseCategoryTotal(this.name, this.count, this.amount);

  final String name;
  final num count;
  final num amount;
}

class ExpensesPage {
  ExpensesPage({
    required this.expenses,
    required this.totalPages,
    required this.byStatus,
    required this.byCategory,
  });

  final List<Expense> expenses;
  final int totalPages;
  final Map<String, ExpenseStatusTotal> byStatus;
  final List<ExpenseCategoryTotal> byCategory;

  factory ExpensesPage.fromJson(Map<String, dynamic> json) {
    final totals = fMap(json['totals']);
    final byStatus = fMap(totals['byStatus']);
    return ExpensesPage(
      expenses: fList(json['expenses'], 'expenses').map(Expense.fromJson).toList(),
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
      byStatus: {
        for (final entry in byStatus.entries)
          entry.key: ExpenseStatusTotal(
              fNum(fMap(entry.value)['count']), fNum(fMap(entry.value)['amount'])),
      },
      byCategory: fList(totals['byCategory'], 'byCategory')
          .map((x) => ExpenseCategoryTotal(
              x['name']?.toString() ?? '—', fNum(x['count']), fNum(x['amount'])))
          .toList(),
    );
  }
}

// ---------------------------------------------------------------------------
// Appointment sources and settlements (items 11–12)
// ---------------------------------------------------------------------------

class AppointmentSource {
  AppointmentSource({
    required this.id,
    required this.name,
    required this.collectedBy,
    required this.shareMethod,
    required this.shareValue,
    this.vatRate,
    this.vatMode,
    this.note,
    required this.isActive,
  });

  final String id;
  final String name;

  /// `clinic` or `source`.
  final String collectedBy;

  /// `percentage` or `fixed`.
  final String shareMethod;
  final num shareValue;
  final num? vatRate;
  final String? vatMode;
  final String? note;
  final bool isActive;

  bool get sourceCollects => collectedBy == 'source';

  factory AppointmentSource.fromJson(Map<String, dynamic> json) {
    final vat = json['vat'];
    return AppointmentSource(
      id: fId(json) ?? '',
      name: json['name']?.toString() ?? '',
      collectedBy: json['collectedBy']?.toString() ?? 'clinic',
      shareMethod: json['shareMethod']?.toString() ?? 'percentage',
      shareValue: fNum(json['shareValue']),
      vatRate: vat is Map ? fNumOrNull(vat['rate']) : null,
      vatMode: vat is Map ? vat['mode']?.toString() : null,
      note: json['note']?.toString(),
      isActive: json['isActive'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'collectedBy': collectedBy,
        'shareMethod': shareMethod,
        'shareValue': shareValue,
        'vat': vatRate == null || vatRate == 0
            ? null
            : {'rate': vatRate, 'mode': vatMode ?? 'exclusive'},
        if (note != null) 'note': note,
        'isActive': isActive,
      };
}

num _round2(num value) => (value * 100).round() / 100;

/// What a source takes from an examination net, as the API computes it
/// (`computeSourceSplit`): its share, the VAT on it, and how the rest splits.
class SourceSplit {
  const SourceSplit({
    required this.share,
    required this.vat,
    required this.take,
    required this.splitBase,
    required this.dueFromSource,
    required this.owedToSource,
  });

  final num share;
  final num vat;

  /// share + VAT: what the source keeps.
  final num take;

  /// What the doctor and branch split.
  final num splitBase;
  final num dueFromSource;
  final num owedToSource;

  static SourceSplit compute({
    required String shareMethod,
    required num shareValue,
    num? vatRate,
    String? vatMode,
    required bool sourceCollects,
    required num net,
  }) {
    final base = net < 0 ? 0 : net;
    num gross = shareMethod == 'percentage'
        ? _round2(base * (shareValue > 100 ? 100 : shareValue) / 100)
        : _round2(shareValue > base ? base : shareValue);
    num share = gross;
    num vat = 0;
    final rate = vatRate ?? 0;
    if (rate > 0) {
      if (vatMode == 'inclusive') {
        vat = _round2(gross * rate / (100 + rate));
        share = _round2(gross - vat);
      } else {
        vat = _round2(gross * rate / 100);
      }
    }
    // Never more than the net: an exclusive VAT on a share of the whole price is cut.
    if (_round2(share + vat) > base) vat = _round2((base - share) < 0 ? 0 : base - share);
    final take = _round2(share + vat);
    final splitBase = _round2(base - take);
    return SourceSplit(
      share: share,
      vat: vat,
      take: take,
      splitBase: splitBase,
      dueFromSource: sourceCollects ? splitBase : 0,
      owedToSource: sourceCollects ? 0 : take,
    );
  }
}

class SettlementItem {
  SettlementItem({
    required this.bill,
    this.billNumber,
    this.patientName,
    this.appointmentDate,
    this.branchName,
    required this.collectedBy,
    required this.net,
    required this.share,
    required this.vat,
    required this.dueFromSource,
    required this.owedToSource,
  });

  final String bill;
  final String? billNumber;
  final String? patientName;
  final DateTime? appointmentDate;
  final String? branchName;
  final String collectedBy;
  final num net;
  final num share;
  final num vat;
  final num dueFromSource;
  final num owedToSource;

  factory SettlementItem.fromJson(Map<String, dynamic> json) => SettlementItem(
        bill: fId(json['bill']) ?? '',
        billNumber: json['billNumber']?.toString(),
        patientName: json['patientName']?.toString() ?? fName(json['patient']),
        appointmentDate: fDate(json['appointmentDate']),
        branchName: fName(json['branch']),
        collectedBy: json['collectedBy']?.toString() ?? 'clinic',
        net: fNum(json['net']),
        share: fNum(json['share']),
        vat: fNum(json['vat']),
        dueFromSource: fNum(json['dueFromSource']),
        owedToSource: fNum(json['owedToSource']),
      );
}

/// Nets what the source owes against what it is owed.
class SettlementTotals {
  const SettlementTotals({
    required this.visits,
    required this.dueFromSource,
    required this.owedToSource,
    required this.amount,
    required this.direction,
  });

  final int visits;
  final num dueFromSource;
  final num owedToSource;
  final num amount;

  /// `in` (the source pays the clinic), `out` (the clinic pays) or `none`.
  final String direction;

  factory SettlementTotals.fromItems(Iterable<SettlementItem> items) {
    num due = 0;
    num owed = 0;
    var visits = 0;
    for (final item in items) {
      due += item.dueFromSource;
      owed += item.owedToSource;
      visits++;
    }
    final balance = _round2(due - owed);
    return SettlementTotals(
      visits: visits,
      dueFromSource: _round2(due),
      owedToSource: _round2(owed),
      amount: balance.abs(),
      direction: balance > 0 ? 'in' : (balance < 0 ? 'out' : 'none'),
    );
  }
}

class SettlementPreview {
  SettlementPreview({required this.sourceName, required this.items});

  final String sourceName;
  final List<SettlementItem> items;

  factory SettlementPreview.fromJson(Map<String, dynamic> json) => SettlementPreview(
        sourceName: fName(json['source']) ?? '',
        items: fList(json['items'], 'items').map(SettlementItem.fromJson).toList(),
      );
}

class Settlement {
  Settlement({
    required this.id,
    required this.settlementNumber,
    required this.sourceName,
    this.branchName,
    this.periodFrom,
    this.periodTo,
    required this.items,
    required this.totalDueFromSource,
    required this.totalOwedToSource,
    required this.amount,
    required this.direction,
    this.paymentMethod,
    this.note,
    required this.status,
    this.voidedBy,
    this.voidedAt,
    this.voidReason,
    this.createdBy,
    this.createdAt,
  });

  final String id;
  final String settlementNumber;
  final String sourceName;
  final String? branchName;
  final DateTime? periodFrom;
  final DateTime? periodTo;
  final List<SettlementItem> items;
  final num totalDueFromSource;
  final num totalOwedToSource;
  final num amount;
  final String direction;
  final String? paymentMethod;
  final String? note;
  final String status;
  final String? voidedBy;
  final DateTime? voidedAt;
  final String? voidReason;
  final String? createdBy;
  final DateTime? createdAt;

  bool get isVoided => status == 'voided';

  String get directionLabel => direction == 'in'
      ? 'Received from the source'
      : direction == 'out'
          ? 'Paid to the source'
          : 'Nothing to pay (balanced)';

  factory Settlement.fromJson(Map<String, dynamic> json) => Settlement(
        id: fId(json) ?? '',
        settlementNumber: json['settlementNumber']?.toString() ?? '',
        sourceName: json['sourceName']?.toString() ?? fName(json['source']) ?? '',
        branchName: fName(json['branch']),
        periodFrom: fDate(json['periodFrom']),
        periodTo: fDate(json['periodTo']),
        items: fList(json['items'], 'items').map(SettlementItem.fromJson).toList(),
        totalDueFromSource: fNum(json['totalDueFromSource']),
        totalOwedToSource: fNum(json['totalOwedToSource']),
        amount: fNum(json['amount']),
        direction: json['direction']?.toString() ?? 'none',
        paymentMethod: fName(json['paymentMethod'], 'title'),
        note: json['note']?.toString(),
        status: json['status']?.toString() ?? 'active',
        voidedBy: fName(json['voidedBy']),
        voidedAt: fDate(json['voidedAt']),
        voidReason: json['voidReason']?.toString(),
        createdBy: fName(json['createdBy']),
        createdAt: fDate(json['createdAt']),
      );
}

// ---------------------------------------------------------------------------
// Branch money (items 5–6)
// ---------------------------------------------------------------------------

class CashCell {
  const CashCell({
    required this.accountId,
    required this.name,
    required this.opening,
    required this.moneyIn,
    required this.moneyOut,
    required this.closing,
  });

  final String accountId;
  final String name;
  final num opening;
  final num moneyIn;
  final num moneyOut;
  final num closing;

  factory CashCell.fromJson(Map<String, dynamic> json) => CashCell(
        accountId: json['accountId']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        opening: fNum(json['opening']),
        moneyIn: fNum(json['in']),
        moneyOut: fNum(json['out']),
        closing: fNum(json['closing']),
      );
}

class BranchCashRow {
  BranchCashRow({this.branchName, required this.methods, required this.totals});

  /// Null: entries with no branch, and opening balances.
  final String? branchName;
  final List<CashCell> methods;
  final CashCell totals;
}

class BranchCashReport {
  BranchCashReport({required this.rows, required this.totals});

  final List<BranchCashRow> rows;
  final List<CashCell> totals;
  num get closing => totals.fold<num>(0, (sum, cell) => sum + cell.closing);

  factory BranchCashReport.fromJson(Map<String, dynamic> json) {
    final totals = fMap(json['totals']);
    return BranchCashReport(
      rows: fList(json['rows'], 'rows')
          .map((row) => BranchCashRow(
                branchName: fName(row['branch']),
                methods: fList(row['methods'], 'methods').map(CashCell.fromJson).toList(),
                totals: CashCell.fromJson(fMap(row['totals'])),
              ))
          .toList(),
      totals: fList(totals['methods'], 'methods').map(CashCell.fromJson).toList(),
    );
  }
}

class NamedAmount {
  const NamedAmount(this.name, this.amount);

  final String name;
  final num amount;
}

class BranchSummary {
  BranchSummary({
    required this.branchName,
    required this.collected,
    required this.collectedByMethod,
    required this.earnings,
    required this.earningsByKind,
    required this.doctorsCommission,
    this.assistantsCommission = 0,
    required this.owedToSources,
    required this.dueFromSources,
    required this.expenses,
    required this.expensesByCategory,
    required this.net,
  });

  final String branchName;
  final num collected;
  final List<NamedAmount> collectedByMethod;
  final num earnings;
  final Map<String, num> earningsByKind;
  /// Primary + assistant (cycle 5); [assistantsCommission] is the assistants' part.
  final num doctorsCommission;
  final num assistantsCommission;
  final num owedToSources;
  final num dueFromSources;
  final num expenses;
  final List<NamedAmount> expensesByCategory;
  final num net;

  factory BranchSummary.fromJson(Map<String, dynamic> json) {
    final collected = fMap(json['collected']);
    final earnings = fMap(json['earnings']);
    final sources = fMap(json['sources']);
    final expenses = fMap(json['expenses']);
    return BranchSummary(
      branchName: fName(json['branch']) ?? '—',
      collected: fNum(collected['total']),
      collectedByMethod: fList(collected['byPaymentMethod'], 'byPaymentMethod')
          .map((x) => NamedAmount(fName(x['paymentMethod'], 'title') ?? '—', fNum(x['amount'])))
          .toList(),
      earnings: fNum(earnings['total']),
      earningsByKind: {
        for (final entry in fMap(earnings['byKind']).entries) entry.key: fNum(entry.value),
      },
      doctorsCommission: fNum(json['doctorsCommission']),
      assistantsCommission: fNum(fMap(json['doctorsCommissionSplit'])['assistant']),
      owedToSources: fNum(sources['owedToSources']),
      dueFromSources: fNum(sources['dueFromSources']),
      expenses: fNum(expenses['total']),
      expensesByCategory: fList(expenses['byCategory'], 'byCategory')
          .map((x) => NamedAmount(fName(x['category']) ?? '—', fNum(x['amount'])))
          .toList(),
      net: fNum(json['net']),
    );
  }
}

class BranchSummaryReport {
  BranchSummaryReport({required this.branches, required this.totals});

  final List<BranchSummary> branches;
  final Map<String, num> totals;

  factory BranchSummaryReport.fromJson(Map<String, dynamic> json) => BranchSummaryReport(
        branches: fList(json['branches'], 'branches').map(BranchSummary.fromJson).toList(),
        totals: {
          for (final entry in fMap(json['totals']).entries) entry.key: fNum(entry.value),
        },
      );
}
