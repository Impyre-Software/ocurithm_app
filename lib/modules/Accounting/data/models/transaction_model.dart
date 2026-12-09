import 'package:ocurithm/modules/Accounting/data/models/account_model.dart';

class TransactionModel {
  TransactionModel({
    required this.transactions,
    this.total,
    this.totalPages,
    this.success,
  });

  final List<AccountTransaction> transactions;
  final num? total;
  final num? totalPages;
  final bool? success;

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    return TransactionModel(
      transactions: json["transactions"] == null
          ? []
          : List<AccountTransaction>.from(
              json["transactions"]!.map((x) => AccountTransaction.fromJson(x))),
      total: json["total"],
      totalPages: json["totalPages"],
      success: json["success"],
    );
  }

  Map<String, dynamic> toJson() => {
        "transactions": transactions.map((x) => x.toJson()).toList(),
        "total": total,
        "totalPages": totalPages,
        "success": success,
      };
}

class AccountTransaction {
  AccountTransaction({
    this.fromAccount,
    this.toAccount,
    this.amount,
    this.source,
    this.note,
    this.date,
    this.id,
    this.createdAt,
    this.kind,
    this.patientName,
    this.patientId,
    this.billingId,
    this.billNumber,
    this.paymentMethodTitle,
    this.appointmentDate,
    this.isReversed = false,
    this.createdByName,
    this.branchName,
    this.toBranchName,
    this.entityId,
  });

  /// The branch the money belongs to (cycle 4 item 5); null: unassigned.
  final String? branchName;

  /// A cash handover between branches: where the money went.
  final String? toBranchName;

  /// The expense or settlement an entry came from (`source` says which).
  final String? entityId;

  /// What the entry means (payment, refund, doctorShare…); null on entries
  /// written before kinds existed.
  final String? kind;
  final String? patientName;
  final String? patientId;
  final String? billingId;
  final String? billNumber;
  final String? paymentMethodTitle;
  final DateTime? appointmentDate;
  final bool isReversed;
  final String? createdByName;

  /// A single-sided credit (no from) or debit (no to), as opposed to a transfer.
  bool get isSingleSided => fromAccount == null || toAccount == null;

  /// `Payment`, `Doctor share`, `Reversal`…, or the source for older entries.
  String get label {
    const labels = {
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
    if (kind != null && labels.containsKey(kind)) return labels[kind]!;
    if ((source ?? 'manual') == 'manual') return 'Manual';
    return '${source!.toUpperCase()} (before bills)';
  }

  final Account? fromAccount;
  final Account? toAccount;
  final num? amount;
  final String? source;
  final String? note;
  final DateTime? date;
  final String? id;
  final DateTime? createdAt;

  factory AccountTransaction.fromJson(Map<String, dynamic> json) {
    return AccountTransaction(
      fromAccount: json["fromAccount"] == null ? null : Account.fromJson(json["fromAccount"]),
      toAccount: json["toAccount"] == null ? null : Account.fromJson(json["toAccount"]),
      amount: json["amount"],
      source: json["source"],
      note: json["note"],
      date: DateTime.tryParse(json["date"] ?? ""),
      id: json["id"],
      createdAt: DateTime.tryParse(json["createdAt"] ?? ""),
      kind: json["kind"]?.toString(),
      patientName: json["patient"] is Map ? json["patient"]["name"]?.toString() : null,
      patientId: json["patient"] is Map ? json["patient"]["id"]?.toString() : null,
      billingId: json["billing"] is Map ? json["billing"]["id"]?.toString() : null,
      billNumber: json["billing"] is Map ? json["billing"]["billNumber"]?.toString() : null,
      paymentMethodTitle:
          json["paymentMethod"] is Map ? json["paymentMethod"]["title"]?.toString() : null,
      appointmentDate: json["appointment"] is Map
          ? DateTime.tryParse(json["appointment"]["datetime"]?.toString() ?? "")?.toLocal()
          : null,
      isReversed: json["reversedBy"] != null,
      createdByName: json["createdBy"] is Map ? json["createdBy"]["name"]?.toString() : null,
      branchName: json["branch"] is Map ? json["branch"]["name"]?.toString() : null,
      toBranchName: json["toBranch"] is Map ? json["toBranch"]["name"]?.toString() : null,
      entityId: json["entityId"] is Map
          ? (json["entityId"]["id"] ?? json["entityId"]["_id"])?.toString()
          : json["entityId"]?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        "fromAccount": fromAccount?.toJson(),
        "toAccount": toAccount?.toJson(),
        "amount": amount,
        "source": source,
        "note": note,
        "date": date?.toIso8601String(),
        "id": id,
        "createdAt": createdAt?.toIso8601String(),
      };
}
