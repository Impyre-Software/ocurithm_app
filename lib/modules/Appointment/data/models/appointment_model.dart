import 'dart:developer';

import '../../../Branch/data/model/branches_model.dart';
import '../../../Clinics/data/model/clinics_model.dart';
import '../../../Doctor/data/model/doctor_model.dart';
import '../../../Examination Type/data/model/examination_type_model.dart';
import '../../../Patient/data/model/patients_model.dart';
import '../../../Payment Methods/data/model/payment_method_model.dart';
import '../../../Billing/data/models/billing_models.dart';

class AppointmentModel {
  AppointmentModel({
    required this.appointments,
    required this.total,
    required this.totalPages,
    required this.error,
  });

  List<Appointment> appointments;
  num? total;
  num? totalPages;
  String? error;

  factory AppointmentModel.fromJson(Map<String, dynamic> json) {
    return AppointmentModel(
      appointments: json["appointments"] == null
          ? []
          : List<Appointment>.from(
              json["appointments"]!.map((x) => Appointment.fromJson(x))),
      total: json["total"],
      totalPages: json["totalPages"],
      error: json["error"],
    );
  }

  Map<String, dynamic> toJson() => {
        "appointments": appointments.map((x) => x.toJson()).toList(),
        "total": total,
        "totalPages": totalPages,
      };
}

class Appointment {
  Appointment({
    required this.clinic,
    required this.patient,
    required this.branch,
    required this.doctor,
    required this.examinationType,
    required this.datetime,
    required this.paymentMethod,
    required this.status,
    required this.note,
    required this.price,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    required this.id,
    this.sequence,
    this.error,
    this.arrivedAt,
    this.saveReason,
    this.cancellationReason,
    this.billing,
    this.source,
    this.assistantDoctor,
  });

  Clinic? clinic;
  Patient? patient;
  Branch? branch;
  Doctor? doctor;
  ExaminationType? examinationType;
  DateTime? datetime;
  PaymentMethod? paymentMethod;
  String? status;
  String? note;
  String? error;
  num? price;
  CreatedBy? createdBy;
  DateTime? createdAt;
  DateTime? updatedAt;
  String? id;

  /// Per-doctor, per-day queue position — null on legacy rows the backfill
  /// script hasn't reached, or when the server hasn't assigned one yet.
  num? sequence;

  /// Server-set when the patient is checked in (status → Arrived). Local time.
  DateTime? arrivedAt;

  /// Present only while [status] is `Saved`: why the visit was parked (latest save).
  AppointmentSaveReason? saveReason;

  /// Set when the appointment was cancelled.
  AppointmentCancellationReason? cancellationReason;

  /// The bill's payment summary; null for appointments booked before bills.
  BillingSummary? billing;

  /// The appointment source it was booked through (cycle 4 item 11), or null.
  BillSource? source;

  /// A second doctor on the visit (cycle 5), or null. Prints stay with [doctor].
  AssistantRef? assistantDoctor;

  factory Appointment.fromJson(Map<String, dynamic> json) {
    try {
      return Appointment(
        clinic: json["clinic"] == null ? null : Clinic.fromJson(json["clinic"]),
        patient:
            json["patient"] == null ? null : Patient.fromJson(json["patient"]),
        branch: json["branch"] == null ? null : Branch.fromJson(json["branch"]),
        doctor: json["doctor"] == null ? null : Doctor.fromJson(json["doctor"]),
        assistantDoctor: AssistantRef.fromJson(json["assistantDoctor"]),
        examinationType: json["examinationType"] == null
            ? null
            : ExaminationType.fromJson(json["examinationType"]),
        datetime: json["datetime"] == null
            ? null
            : DateTime.tryParse(json["datetime"])!.toLocal(),
        paymentMethod: json["paymentMethod"] == null
            ? null
            : PaymentMethod.fromJson(json["paymentMethod"]),
        status: json["status"],
        note: json["note"],
        error: json["error"],
        price: json["price"],
        createdBy: json["createdBy"] == null
            ? null
            : json["createdBy"] is String
                ? CreatedBy(name: "", id: json["createdBy"])
                : CreatedBy.fromJson(json["createdBy"]),
        createdAt: DateTime.tryParse(json["createdAt"] ?? ""),
        updatedAt: DateTime.tryParse(json["updatedAt"] ?? ""),
        id: json["id"],
        sequence: json["sequence"],
        arrivedAt: json["arrivedAt"] == null
            ? null
            : DateTime.tryParse(json["arrivedAt"].toString())?.toLocal(),
        saveReason: json["saveReason"] is Map<String, dynamic>
            ? AppointmentSaveReason.fromJson(json["saveReason"])
            : null,
        cancellationReason: json["cancellationReason"] is Map
            ? AppointmentCancellationReason.fromJson(
                Map<String, dynamic>.from(json["cancellationReason"]))
            : null,
        billing: json["billing"] is Map
            ? BillingSummary.fromJson(Map<String, dynamic>.from(json["billing"]))
            : null,
        source: BillSource.fromJson(json["source"]),
      );
    } catch (e) {
      log(e.toString());
      throw e;
    }
  }

  Map<String, dynamic> toJson() => {
        "clinic": clinic?.toJson(),
        "patient": patient?.toJson(),
        "branch": branch?.toJson(),
        "doctor": doctor?.toJson(),
        "examinationType": examinationType?.toJson(),
        "datetime": datetime?.toIso8601String(),
        "paymentMethod": paymentMethod?.toJson(),
        "status": status,
        "note": note,
        "price": price,
        "createdBy": createdBy?.toJson(),
        "createdAt": createdAt?.toIso8601String(),
        "updatedAt": updatedAt?.toIso8601String(),
        "id": id,
        "sequence": sequence,
        "arrivedAt": arrivedAt?.toUtc().toIso8601String(),
        "saveReason": saveReason?.toJson(),
        "cancellationReason": cancellationReason?.toJson(),
        "billing": billing?.toJson(),
        "source": source == null
            ? null
            : {"id": source!.id, "name": source!.name, "collectedBy": source!.collectedBy},
        "assistantDoctor": assistantDoctor?.toJson(),
      };

  Appointment copyWith({
    Clinic? clinic,
    Patient? patient,
    Branch? branch,
    Doctor? doctor,
    ExaminationType? examinationType,
    DateTime? datetime,
    PaymentMethod? paymentMethod,
    String? status,
    String? note,
    num? price,
    CreatedBy? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? id,
    num? sequence,
    String? error,
    DateTime? arrivedAt,
    AppointmentSaveReason? saveReason,
    AppointmentCancellationReason? cancellationReason,
    BillingSummary? billing,
    BillSource? source,
    AssistantRef? assistantDoctor,
  }) {
    return Appointment(
      clinic: clinic ?? this.clinic,
      patient: patient ?? this.patient,
      branch: branch ?? this.branch,
      doctor: doctor ?? this.doctor,
      examinationType: examinationType ?? this.examinationType,
      datetime: datetime ?? this.datetime,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      status: status ?? this.status,
      note: note ?? this.note,
      price: price ?? this.price,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      id: id ?? this.id,
      sequence: sequence ?? this.sequence,
      error: error ?? this.error,
      arrivedAt: arrivedAt ?? this.arrivedAt,
      saveReason: saveReason ?? this.saveReason,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      billing: billing ?? this.billing,
      source: source ?? this.source,
      assistantDoctor: assistantDoctor ?? this.assistantDoctor,
    );
  }

  /// The save reason to show beside the status, or null. Read only while the visit
  /// is parked, so a row whose status changed locally never keeps a stale reason.
  String? get saveReasonName {
    if (status != 'Saved') return null;
    final name = saveReason?.name?.trim();
    return (name == null || name.isEmpty) ? null : name;
  }

  /// The reason shown beside the status: the save reason while parked, the
  /// cancellation reason once cancelled, otherwise null. Keyed on the status so a
  /// row whose status changed locally never keeps a stale reason.
  String? get statusReason {
    if (status == 'Saved') return saveReasonName;
    if (status == 'Cancelled') return cancellationReason?.displayText;
    return null;
  }

  /// The note, trimmed; null when there is nothing worth showing.
  String? get visibleNote {
    final text = note?.trim();
    return (text == null || text.isEmpty) ? null : text;
  }
}

/// The fixed cancellation reasons in display order. Codes match the API's
/// `CancellationReasonCode`; `other` requires a typed note. Mirrors web's
/// `lib/appointment-status.ts`.
const List<MapEntry<String, String>> cancellationReasons = [
  MapEntry('patient_request', 'Patient requested'),
  MapEntry('no_show', "Patient didn't show up"),
  MapEntry('doctor_unavailable', 'Doctor unavailable'),
  MapEntry('booked_by_mistake', 'Booked by mistake / duplicate'),
  MapEntry('rescheduled', 'Rescheduled to another appointment'),
  MapEntry('clinic_closed', 'Clinic closed / emergency'),
  MapEntry('other', 'Other'),
];

const int cancellationNoteMaxLength = 300;

/// Why an appointment was cancelled.
class AppointmentCancellationReason {
  const AppointmentCancellationReason({required this.code, this.note});

  final String code;

  /// Required for `other`.
  final String? note;

  /// "Patient didn't show up", or the typed text for Other.
  String? get displayText {
    final typed = note?.trim();
    if (code == 'other') {
      return (typed == null || typed.isEmpty) ? 'Other' : typed;
    }
    for (final reason in cancellationReasons) {
      if (reason.key == code) return reason.value;
    }
    return (typed == null || typed.isEmpty) ? null : typed;
  }

  factory AppointmentCancellationReason.fromJson(Map<String, dynamic> json) =>
      AppointmentCancellationReason(
        code: '${json["code"] ?? ''}',
        note: json["note"]?.toString(),
      );

  Map<String, dynamic> toJson() => {
        "code": code,
        if (note != null && note!.trim().isNotEmpty) "note": note!.trim(),
      };
}

/// Why a parked visit was saved, as returned beside a `Saved` appointment.
class AppointmentSaveReason {
  AppointmentSaveReason({required this.name, this.savedAt});

  String? name;
  DateTime? savedAt;

  factory AppointmentSaveReason.fromJson(Map<String, dynamic> json) {
    return AppointmentSaveReason(
      name: json["name"]?.toString(),
      savedAt: json["savedAt"] == null
          ? null
          : DateTime.tryParse(json["savedAt"].toString())?.toLocal(),
    );
  }

  Map<String, dynamic> toJson() => {
        "name": name,
        "savedAt": savedAt?.toUtc().toIso8601String(),
      };
}

class CreatedBy {
  CreatedBy({
    required this.name,
    required this.id,
  });

  String? name;
  String? id;

  factory CreatedBy.fromJson(Map<String, dynamic> json) {
    return CreatedBy(
      name: json["name"],
      id: json["id"],
    );
  }

  Map<String, dynamic> toJson() => {
        "name": name,
        "id": id,
      };
}

class AppointmentClinic {
  AppointmentClinic({
    required this.name,
    required this.id,
  });

  String? name;
  String? id;

  factory AppointmentClinic.fromJson(Map<String, dynamic> json) {
    return AppointmentClinic(
      name: json["name"],
      id: json["id"],
    );
  }

  Map<String, dynamic> toJson() => {
        "name": name,
        "id": id,
      };
}

class BranchElement {
  BranchElement({
    required this.branch,
    required this.availableFrom,
    required this.availableTo,
    required this.availableDays,
    required this.id,
    required this.branchId,
  });

  BranchBranch? branch;
  String? availableFrom;
  String? availableTo;
  List<String> availableDays;
  String? id;
  String? branchId;

  factory BranchElement.fromJson(Map<String, dynamic> json) {
    return BranchElement(
      branch:
          json["branch"] == null ? null : BranchBranch.fromJson(json["branch"]),
      availableFrom: json["availableFrom"],
      availableTo: json["availableTo"],
      availableDays: json["availableDays"] == null
          ? []
          : List<String>.from(json["availableDays"]!.map((x) => x)),
      id: json["_id"],
      branchId: json["id"],
    );
  }

  Map<String, dynamic> toJson() => {
        "branch": branch?.toJson(),
        "availableFrom": availableFrom,
        "availableTo": availableTo,
        "availableDays": availableDays.map((x) => x).toList(),
        "_id": id,
        "id": branchId,
      };
}

class BranchBranch {
  BranchBranch({
    required this.clinic,
    required this.code,
    required this.name,
    required this.address,
    required this.phone,
    required this.openTime,
    required this.closeTime,
    required this.workDays,
    required this.createdAt,
    required this.updatedAt,
    required this.id,
  });

  String? clinic;
  String? code;
  String? name;
  String? address;
  String? phone;
  String? openTime;
  String? closeTime;
  List<String> workDays;
  DateTime? createdAt;
  DateTime? updatedAt;
  String? id;

  factory BranchBranch.fromJson(Map<String, dynamic> json) {
    return BranchBranch(
      clinic: json["clinic"],
      code: json["code"],
      name: json["name"],
      address: json["address"],
      phone: json["phone"],
      openTime: json["openTime"],
      closeTime: json["closeTime"],
      workDays: json["workDays"] == null
          ? []
          : List<String>.from(json["workDays"]!.map((x) => x)),
      createdAt: DateTime.tryParse(json["createdAt"] ?? ""),
      updatedAt: DateTime.tryParse(json["updatedAt"] ?? ""),
      id: json["id"],
    );
  }

  Map<String, dynamic> toJson() => {
        "clinic": clinic,
        "code": code,
        "name": name,
        "address": address,
        "phone": phone,
        "openTime": openTime,
        "closeTime": closeTime,
        "workDays": workDays.map((x) => x).toList(),
        "createdAt": createdAt?.toIso8601String(),
        "updatedAt": updatedAt?.toIso8601String(),
        "id": id,
      };
}

class DoctorClinic {
  DoctorClinic({
    required this.name,
    required this.description,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    required this.id,
  });

  String? name;
  String? description;
  bool? isActive;
  DateTime? createdAt;
  DateTime? updatedAt;
  String? id;

  factory DoctorClinic.fromJson(Map<String, dynamic> json) {
    return DoctorClinic(
      name: json["name"],
      description: json["description"],
      isActive: json["isActive"],
      createdAt: DateTime.tryParse(json["createdAt"] ?? ""),
      updatedAt: DateTime.tryParse(json["updatedAt"] ?? ""),
      id: json["id"],
    );
  }

  Map<String, dynamic> toJson() => {
        "name": name,
        "description": description,
        "isActive": isActive,
        "createdAt": createdAt?.toIso8601String(),
        "updatedAt": updatedAt?.toIso8601String(),
        "id": id,
      };
}

/// The appointment's assistant doctor (cycle 5): id, name and the linked user.
class AssistantRef {
  AssistantRef({required this.id, this.name, this.user});

  final String id;
  final String? name;
  final String? user;

  static AssistantRef? fromJson(dynamic json) {
    if (json is Map) {
      final id = (json["id"] ?? json["_id"])?.toString();
      if (id == null) return null;
      final user = json["user"];
      return AssistantRef(
        id: id,
        name: json["name"]?.toString(),
        user: user is Map ? (user["id"] ?? user["_id"])?.toString() : user?.toString(),
      );
    }
    if (json is String && json.isNotEmpty) return AssistantRef(id: json);
    return null;
  }

  Map<String, dynamic> toJson() => {"id": id, "name": name, "user": user};
}
