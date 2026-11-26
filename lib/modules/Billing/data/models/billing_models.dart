// Appointment bills, payments, discounts and coupons (fixes cycle 3); appointment
// sources on bills (cycle 4).
// Mirrors the API's `billings` and `coupons` responses and web's `types/billing.ts`.

import 'dart:math';

num _num(dynamic value) => value is num ? value : num.tryParse('$value') ?? 0;

String? _id(dynamic value) {
  if (value == null) return null;
  if (value is String) return value;
  if (value is Map) return (value['id'] ?? value['_id'])?.toString();
  return value.toString();
}

String? _name(dynamic value, [String key = 'name']) =>
    value is Map ? value[key]?.toString() : null;

DateTime? _date(dynamic value) =>
    value == null ? null : DateTime.tryParse(value.toString())?.toLocal();

/// `1,250 EGP`, or `Free` for 0 when asked.
String formatMoney(num? value, {bool freeForZero = false}) {
  final amount = value ?? 0;
  if (freeForZero && amount == 0) return 'Free';
  final fixed = amount % 1 == 0 ? amount.toStringAsFixed(0) : amount.toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0].replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (match) => '${match[1]},');
  return '${parts.length > 1 ? '$whole.${parts[1]}' : whole} EGP';
}

const Map<String, String> paymentStatusLabels = {
  'noCharge': 'Free',
  'unpaid': 'Unpaid',
  'partial': 'Partially paid',
  'paid': 'Paid',
  'overpaid': 'Overpaid',
};

const Map<String, String> paymentStageLabels = {
  'booking': 'At booking',
  'checkIn': 'At check-in',
  'collection': 'Collected',
  'cancellation': 'On cancellation',
  'adjustment': 'Adjustment',
  'legacy': 'Before bills',
};

const Map<String, String> transactionKindLabels = {
  'manual': 'Manual',
  'payment': 'Payment',
  'refund': 'Refund',
  'doctorShare': 'Doctor share',
  'assistantShare': 'Assistant share',
  'branchShare': 'Branch share',
  'addOnCredit': 'Add-on credit',
  'cancellationFee': 'Cancellation fee',
  'supplierPayable': 'Supplier payable',
  'expense': 'Expense',
  'sourceShare': 'Source share',
  'sourceReceivable': 'Due from source',
  'sourceSettlement': 'Source settlement',
  'reversal': 'Reversal',
};

/// One id per money action (collect, refund, check-in, discount, settlement): a
/// double tap or a network retry with the same id records nothing twice.
String newRequestId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// The appointment source a visit came through (a snapshot of its terms).
class BillSource {
  BillSource({
    required this.id,
    required this.name,
    required this.collectedBy,
    this.shareMethod,
    this.shareValue,
    this.vatRate,
    this.vatMode,
  });

  final String id;
  final String name;

  /// `clinic` (the patient pays the clinic) or `source` (the source pays).
  final String collectedBy;
  final String? shareMethod;
  final num? shareValue;
  final num? vatRate;
  final String? vatMode;

  bool get sourceCollects => collectedBy == 'source';
  String get collectedByLabel =>
      sourceCollects ? 'The source pays' : 'The patient pays the clinic';

  static BillSource? fromJson(dynamic json) {
    if (json is! Map) return null;
    final vat = json['vat'];
    return BillSource(
      id: _id(json['id'] ?? json['source']) ?? '',
      name: json['name']?.toString() ?? '',
      collectedBy: json['collectedBy']?.toString() ?? 'clinic',
      shareMethod: json['shareMethod']?.toString(),
      shareValue: json['shareValue'] == null ? null : _num(json['shareValue']),
      vatRate: vat is Map ? _num(vat['rate']) : null,
      vatMode: vat is Map ? vat['mode']?.toString() : null,
    );
  }
}

String describeAdjustment(String type, num value) =>
    type == 'percentage' ? '${value % 1 == 0 ? value.toInt() : value}%' : formatMoney(value);

/// What appointment lists carry for the card's payment badge.
class BillingSummary {
  BillingSummary({
    required this.id,
    this.billNumber,
    required this.total,
    required this.balanceDue,
    required this.paymentStatus,
    required this.status,
  });

  final String id;
  final String? billNumber;
  final num total;
  final num balanceDue;
  final String paymentStatus;
  final String status;

  bool get isOpen => status == 'open';
  num get amountDue => isOpen && balanceDue > 0 ? balanceDue : 0;
  num get overpaid => isOpen && balanceDue < 0 ? -balanceDue : 0;
  num get paidNet => total - balanceDue;

  /// `Partially paid · Due 150 EGP`, `Overpaid 50 EGP`, `Paid`, `Free`.
  String get badgeText {
    if (!isOpen) {
      return total > 0 ? 'Cancelled · fee ${formatMoney(total)}' : 'Cancelled · refunded';
    }
    switch (paymentStatus) {
      case 'unpaid':
      case 'partial':
        return '${paymentStatusLabels[paymentStatus]} · Due ${formatMoney(balanceDue)}';
      case 'overpaid':
        return 'Overpaid ${formatMoney(-balanceDue)}';
      default:
        return paymentStatusLabels[paymentStatus] ?? paymentStatus;
    }
  }

  factory BillingSummary.fromJson(Map<String, dynamic> json) => BillingSummary(
        id: json['id'].toString(),
        billNumber: json['billNumber']?.toString(),
        total: _num(json['total']),
        balanceDue: _num(json['balanceDue']),
        paymentStatus: json['paymentStatus']?.toString() ?? 'noCharge',
        status: json['status']?.toString() ?? 'open',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'billNumber': billNumber,
        'total': total,
        'balanceDue': balanceDue,
        'paymentStatus': paymentStatus,
        'status': status,
      };
}

class BillLine {
  BillLine({
    required this.id,
    required this.kind,
    required this.name,
    required this.amount,
    this.addedBy,
    this.voided = false,
    this.voidReason,
  });

  final String id;
  final String kind;
  final String name;
  final num amount;
  final String? addedBy;
  final bool voided;
  final String? voidReason;

  String get kindLabel =>
      const {'examination': 'Examination', 'addOn': 'Add-on', 'fee': 'Fee'}[kind] ?? kind;

  factory BillLine.fromJson(Map<String, dynamic> json) => BillLine(
        id: json['id'].toString(),
        kind: json['kind']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        amount: _num(json['amount']),
        addedBy: _name(json['addedBy']),
        voided: json['voided'] == true,
        voidReason: json['voidReason']?.toString(),
      );
}

class BillPayment {
  BillPayment({
    required this.id,
    required this.kind,
    required this.amount,
    this.paymentMethodId,
    this.paymentMethodTitle,
    required this.stage,
    this.note,
    this.by,
    this.at,
  });

  final String id;
  final String kind;
  final num amount;
  final String? paymentMethodId;
  final String? paymentMethodTitle;
  final String stage;
  final String? note;
  final String? by;
  final DateTime? at;

  bool get isRefund => kind == 'refund';

  factory BillPayment.fromJson(Map<String, dynamic> json) => BillPayment(
        id: json['id'].toString(),
        kind: json['kind']?.toString() ?? 'payment',
        amount: _num(json['amount']),
        paymentMethodId: _id(json['paymentMethod']),
        paymentMethodTitle: _name(json['paymentMethod'], 'title'),
        stage: json['stage']?.toString() ?? '',
        note: json['note']?.toString(),
        by: _name(json['by']),
        at: _date(json['at']),
      );
}

class BillLedgerEntry {
  BillLedgerEntry({
    required this.id,
    this.createdAt,
    this.kind,
    required this.source,
    required this.isCredit,
    this.accountName,
    required this.amount,
    this.isReversed = false,
  });

  final String id;
  final DateTime? createdAt;
  final String? kind;
  final String source;
  final bool isCredit;
  final String? accountName;
  final num amount;
  final bool isReversed;

  String get label =>
      transactionKindLabels[kind ?? ''] ?? (source == 'manual' ? 'Manual' : 'Before bills');

  factory BillLedgerEntry.fromJson(Map<String, dynamic> json) => BillLedgerEntry(
        id: json['id'].toString(),
        createdAt: _date(json['createdAt']),
        kind: json['kind']?.toString(),
        source: json['source']?.toString() ?? '',
        isCredit: json['direction'] == 'credit',
        accountName: _name(json['account']),
        amount: _num(json['amount']),
        isReversed: json['reversedBy'] != null,
      );
}

class Bill {
  Bill({
    required this.id,
    required this.billNumber,
    this.clinicName,
    this.patientId,
    this.patientName,
    this.patientSerial,
    this.patientPhone,
    this.examinationId,
    this.branchName,
    this.branchAddress,
    this.branchPhone,
    this.doctorName,
    this.appointmentDate,
    required this.lines,
    this.discount,
    this.coupon,
    required this.payments,
    required this.commissionPct,
    this.assistantName,
    this.assistantCommissionPct = 0,
    this.checkedInAt,
    required this.discountTotal,
    required this.total,
    required this.paidTotal,
    required this.refundedTotal,
    required this.balanceDue,
    required this.paymentStatus,
    required this.status,
    required this.legacy,
    this.createdAt,
    required this.transactions,
    this.clinicId,
    this.source,
    this.sourceShare = 0,
    this.sourceVat = 0,
    this.sourceCovered = 0,
    this.dueFromSource = 0,
    this.owedToSource = 0,
    this.settlementId,
    this.settlementNumber,
  });

  final String id;
  final String billNumber;
  final String? clinicId;

  /// Cycle 4: the source the visit came through, and what it owes or is owed.
  final BillSource? source;
  final num sourceShare;
  final num sourceVat;

  /// Paid by the source instead of the patient (source collects).
  final num sourceCovered;
  final num dueFromSource;
  final num owedToSource;
  final String? settlementId;
  final String? settlementNumber;
  final String? clinicName;
  final String? patientId;
  final String? patientName;
  final String? patientSerial;
  final String? patientPhone;
  final String? examinationId;
  final String? branchName;
  final String? branchAddress;
  final String? branchPhone;
  final String? doctorName;
  final DateTime? appointmentDate;
  final List<BillLine> lines;
  final Map<String, dynamic>? discount;
  final Map<String, dynamic>? coupon;
  final List<BillPayment> payments;
  final num commissionPct;

  /// The assistant doctor and their commission % (cycle 5).
  final String? assistantName;
  final num assistantCommissionPct;
  final DateTime? checkedInAt;
  final num discountTotal;
  final num total;
  final num paidTotal;
  final num refundedTotal;
  final num balanceDue;
  final String paymentStatus;
  final String status;
  final bool legacy;
  final DateTime? createdAt;
  final List<BillLedgerEntry> transactions;

  bool get isOpen => status == 'open';
  num get netPaid => paidTotal - refundedTotal;

  BillingSummary get summary => BillingSummary(
        id: id,
        billNumber: billNumber,
        total: total,
        balanceDue: balanceDue,
        paymentStatus: paymentStatus,
        status: status,
      );

  /// Net paid per payment method: what each method can refund.
  Map<String, num> get paidByMethod {
    final map = <String, num>{};
    for (final payment in payments) {
      final id = payment.paymentMethodId;
      if (id == null) continue;
      map[id] = (map[id] ?? 0) + (payment.isRefund ? -payment.amount : payment.amount);
    }
    return map;
  }

  String? get adjustmentLabel {
    if (discountTotal <= 0) return null;
    if (coupon != null) {
      return 'Coupon ${coupon!['code']} (${describeAdjustment('${coupon!['type']}', _num(coupon!['value']))})';
    }
    if (discount != null) {
      return 'Discount (${describeAdjustment('${discount!['type']}', _num(discount!['value']))}) · ${discount!['reason'] ?? ''}';
    }
    return null;
  }

  factory Bill.fromJson(Map<String, dynamic> json) => Bill(
        id: json['id'].toString(),
        billNumber: json['billNumber']?.toString() ?? '',
        clinicId: _id(json['clinic']),
        clinicName: _name(json['clinic']),
        patientId: _id(json['patient']),
        patientName: _name(json['patient']),
        patientSerial: _name(json['patient'], 'serialNumber'),
        patientPhone: _name(json['patient'], 'phone'),
        examinationId: json['examination']?.toString(),
        branchName: _name(json['branch']),
        branchAddress: _name(json['branch'], 'address'),
        branchPhone: _name(json['branch'], 'phone'),
        doctorName: _name(json['doctor']),
        appointmentDate: _date(json['appointmentDate']),
        lines: ((json['lines'] as List?) ?? [])
            .map((x) => BillLine.fromJson(Map<String, dynamic>.from(x)))
            .toList(),
        discount: json['discount'] is Map ? Map<String, dynamic>.from(json['discount']) : null,
        coupon: json['coupon'] is Map ? Map<String, dynamic>.from(json['coupon']) : null,
        payments: ((json['payments'] as List?) ?? [])
            .map((x) => BillPayment.fromJson(Map<String, dynamic>.from(x)))
            .toList(),
        commissionPct: _num(json['commissionPct']),
        assistantName: _name(json['assistantDoctor']),
        assistantCommissionPct: _num(json['assistantCommissionPct']),
        checkedInAt: _date(json['checkedInAt']),
        discountTotal: _num(json['discountTotal']),
        total: _num(json['total']),
        paidTotal: _num(json['paidTotal']),
        refundedTotal: _num(json['refundedTotal']),
        balanceDue: _num(json['balanceDue']),
        paymentStatus: json['paymentStatus']?.toString() ?? 'noCharge',
        status: json['status']?.toString() ?? 'open',
        legacy: json['legacy'] == true,
        createdAt: _date(json['createdAt']),
        transactions: ((json['transactions'] as List?) ?? [])
            .map((x) => BillLedgerEntry.fromJson(Map<String, dynamic>.from(x)))
            .toList(),
        source: BillSource.fromJson(json['source']),
        sourceShare: _num(json['sourceShare']),
        sourceVat: _num(json['sourceVat']),
        sourceCovered: _num(json['sourceCovered']),
        dueFromSource: _num(json['dueFromSource']),
        owedToSource: _num(json['owedToSource']),
        settlementId: _id(json['sourceSettlement']),
        settlementNumber: _name(json['sourceSettlement'], 'settlementNumber'),
      );
}

/// `GET billings/by-appointment/:id`: the bill, or the old ledger rows without one.
class AppointmentBill {
  AppointmentBill({this.bill, required this.transactions});

  final Bill? bill;
  final List<BillLedgerEntry> transactions;

  factory AppointmentBill.fromJson(Map<String, dynamic> json) => AppointmentBill(
        bill: json['billing'] is Map
            ? Bill.fromJson(Map<String, dynamic>.from(json['billing']))
            : null,
        transactions: ((json['transactions'] as List?) ?? [])
            .map((x) => BillLedgerEntry.fromJson(Map<String, dynamic>.from(x)))
            .toList(),
      );
}

class BillListItem {
  BillListItem({
    required this.id,
    required this.billNumber,
    this.patientName,
    this.branchName,
    this.doctorName,
    this.appointmentDate,
    required this.total,
    required this.discountTotal,
    required this.paidNet,
    required this.summary,
    this.couponCode,
    this.legacy = false,
    this.source,
    this.dueFromSource = 0,
    this.owedToSource = 0,
    this.settled = false,
  });

  final String id;
  final String billNumber;
  final BillSource? source;
  final num dueFromSource;
  final num owedToSource;

  /// Included in a source settlement.
  final bool settled;
  final String? patientName;
  final String? branchName;
  final String? doctorName;
  final DateTime? appointmentDate;
  final num total;
  final num discountTotal;
  final num paidNet;
  final BillingSummary summary;
  final String? couponCode;
  final bool legacy;

  factory BillListItem.fromJson(Map<String, dynamic> json) => BillListItem(
        id: json['id'].toString(),
        billNumber: json['billNumber']?.toString() ?? '',
        patientName: _name(json['patient']),
        branchName: _name(json['branch']),
        doctorName: _name(json['doctor']),
        appointmentDate: _date(json['appointmentDate']),
        total: _num(json['total']),
        discountTotal: _num(json['discountTotal']),
        paidNet: _num(json['paidTotal']) - _num(json['refundedTotal']),
        summary: BillingSummary.fromJson(json),
        couponCode: json['couponCode']?.toString(),
        legacy: json['legacy'] == true,
        source: BillSource.fromJson(json['source']),
        dueFromSource: _num(json['dueFromSource']),
        owedToSource: _num(json['owedToSource']),
        settled: json['sourceSettlement'] != null,
      );
}

class BillsSummary {
  BillsSummary({
    this.count = 0,
    this.billed = 0,
    this.discounts = 0,
    this.collected = 0,
    this.refunded = 0,
    this.outstanding = 0,
  });

  final num count;
  final num billed;
  final num discounts;
  final num collected;
  final num refunded;
  final num outstanding;

  factory BillsSummary.fromJson(Map<String, dynamic>? json) => json == null
      ? BillsSummary()
      : BillsSummary(
          count: _num(json['count']),
          billed: _num(json['billed']),
          discounts: _num(json['discounts']),
          collected: _num(json['collected']),
          refunded: _num(json['refunded']),
          outstanding: _num(json['outstanding']),
        );
}

class BillsPage {
  BillsPage({required this.bills, required this.totalPages, required this.summary});

  final List<BillListItem> bills;
  final int totalPages;
  final BillsSummary summary;

  factory BillsPage.fromJson(Map<String, dynamic> json) => BillsPage(
        bills: ((json['billings'] as List?) ?? [])
            .map((x) => BillListItem.fromJson(Map<String, dynamic>.from(x)))
            .toList(),
        totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
        summary: BillsSummary.fromJson(
            json['summary'] is Map ? Map<String, dynamic>.from(json['summary']) : null),
      );
}

class Coupon {
  Coupon({
    required this.id,
    required this.code,
    this.description,
    required this.type,
    required this.value,
    this.validFrom,
    this.validUntil,
    this.maxUses,
    this.maxUsesPerPatient,
    required this.examinationTypes,
    required this.branches,
    required this.isActive,
    required this.usedCount,
  });

  final String id;
  final String code;
  final String? description;
  final String type;
  final num value;
  final DateTime? validFrom;
  final DateTime? validUntil;
  final int? maxUses;
  final int? maxUsesPerPatient;

  /// Pairs of (id, name).
  final List<MapEntry<String, String>> examinationTypes;
  final List<MapEntry<String, String>> branches;
  final bool isActive;
  final int usedCount;

  /// Active · Expired · Upcoming · Used up · Inactive.
  String get stateLabel {
    final now = DateTime.now();
    if (!isActive) return 'Inactive';
    if (validUntil != null && validUntil!.isBefore(now)) return 'Expired';
    if (validFrom != null && validFrom!.isAfter(now)) return 'Upcoming';
    if (maxUses != null && usedCount >= maxUses!) return 'Used up';
    return 'Active';
  }

  static List<MapEntry<String, String>> _refs(dynamic list) => ((list as List?) ?? [])
      .map((x) => MapEntry(_id(x) ?? '', _name(x) ?? '…'))
      .toList();

  factory Coupon.fromJson(Map<String, dynamic> json) => Coupon(
        id: json['id'].toString(),
        code: json['code']?.toString() ?? '',
        description: json['description']?.toString(),
        type: json['type']?.toString() ?? 'percentage',
        value: _num(json['value']),
        validFrom: _date(json['validFrom']),
        validUntil: _date(json['validUntil']),
        maxUses: (json['maxUses'] as num?)?.toInt(),
        maxUsesPerPatient: (json['maxUsesPerPatient'] as num?)?.toInt(),
        examinationTypes: _refs(json['examinationTypes']),
        branches: _refs(json['branches']),
        isActive: json['isActive'] != false,
        usedCount: (json['usedCount'] as num?)?.toInt() ?? 0,
      );
}

class CouponValidation {
  CouponValidation({
    required this.valid,
    required this.message,
    required this.amount,
    required this.total,
    this.code,
  });

  final bool valid;
  final String message;
  final num amount;
  final num total;
  final String? code;

  factory CouponValidation.fromJson(Map<String, dynamic> json) => CouponValidation(
        valid: json['valid'] == true,
        message: json['message']?.toString() ?? '',
        amount: _num(json['amount']),
        total: _num(json['total']),
        code: json['coupon'] is Map ? json['coupon']['code']?.toString() : null,
      );
}

/// A payment method as the money sheets need it.
class PaymentMethodOption {
  PaymentMethodOption({required this.id, required this.title});

  final String id;
  final String title;
}
