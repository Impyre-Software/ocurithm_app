class MakeAppointmentModel {
  MakeAppointmentModel({
    this.patient,
    this.branch,
    this.doctor,
    this.examinationType,
    this.datetime,
    this.paymentMethod,
    this.status,
    this.createBy,
    this.note,
    this.clinic,
    this.id,
    this.payment,
    this.discount,
    this.couponCode,
    this.source,
    this.assistantDoctor,
  });

  /// Edit only: send `null` to remove the source / the discount and coupon.
  bool clearSource = false;
  bool clearAdjustment = false;

  /// Assistant doctor id (cycle 5), sent on create only.
  String? assistantDoctor;

  /// The appointment source id (cycle 4 item 11).
  String? source;

  /// Money taken at booking: `{amount, paymentMethod}`. Without it the booking is
  /// unpaid, and [paymentMethod] must then be left empty: on its own the API reads
  /// it as "paid in full" (what older builds meant).
  Map<String, dynamic>? payment;

  /// `{type: fixed|percentage, value, reason}`; needs `applyDiscounts`.
  Map<String, dynamic>? discount;
  String? couponCode;

  String? patient;
  String? id;
  String? branch;
  String? doctor;
  String? examinationType;
  DateTime? datetime;
  String? paymentMethod;
  String? status;
  String? createBy;
  String? note;
  String? clinic;

  factory MakeAppointmentModel.fromJson(Map<String, dynamic> json) {
    return MakeAppointmentModel(
      patient: json["patient"],
      branch: json["branch"],
      clinic: json["clinic"],
      doctor: json["doctor"],
      examinationType: json["examinationType"],
      datetime: DateTime.tryParse(json["datetime"] ?? ""),
      paymentMethod: json["paymentMethod"],
      status: json["status"],
      createBy: json["createBy"],
      note: json["note"],
      id: json["id"],
    );
  }

  Map<String, dynamic> toJson() => {
        "patient": patient,
        "branch": branch,
        "doctor": doctor,
        "examinationType": examinationType,
        "datetime": datetime?.toIso8601String(),
        "paymentMethod": paymentMethod,
        "status": status,
        "createBy": createBy,
        "note": note,
        "clinic": clinic,
        "id": id,
        if (payment != null) "payment": payment,
        if (discount != null) "discount": discount,
        if (couponCode != null && couponCode!.isNotEmpty) "couponCode": couponCode,
        if (source != null) "source": source,
        if (clearSource && source == null) "source": null,
        if (clearAdjustment) ...{"discount": null, "couponCode": null},
        if (assistantDoctor != null) "assistantDoctor": assistantDoctor,
      };
}
