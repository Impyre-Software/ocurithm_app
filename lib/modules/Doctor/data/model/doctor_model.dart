import 'package:ocurithm/modules/Login/data/model/login_response.dart';

import '../../../Branch/data/model/branches_model.dart';
import '../../../Clinics/data/model/clinics_model.dart';

class DoctorModel {
  DoctorModel({
    required this.doctors,
    this.total,
    this.totalPages,
    this.error,
  });

  List<Doctor> doctors;
  num? total;
  num? totalPages;
  String? error;

  factory DoctorModel.fromJson(Map<String, dynamic> json) {
    return DoctorModel(
      doctors: json["doctors"] == null
          ? []
          : List<Doctor>.from(json["doctors"]!.map((x) => Doctor.fromJson(x))),
      total: json["total"],
      totalPages: json["totalPages"],
      error: json["error"],
    );
  }

  Map<String, dynamic> toJson() => {
        "doctors": doctors.map((x) => x?.toJson()).toList(),
        "total": total,
        "totalPages": totalPages,
        "error": error,
      };
}

class Doctor {
  Doctor(
      {this.name,
      this.image,
      this.phone,
      this.birthDate,
      this.qualifications,
      this.branches,
      this.isActive,
      this.capabilities,
      this.createdAt,
      this.updatedAt,
      this.clinic,
      this.id,
      this.error,
      this.password,
      this.capability,
      this.isConsultant,
      this.appointmentCommissionPercentage,
      this.assistantCommissionPercentage,
      this.userId});

  String? name;
  String? image;
  String? phone;
  Clinic? clinic;
  String? password;
  DateTime? birthDate;
  String? qualifications;
  final List<BranchElement>? branches;
  bool? isActive;
  List<Capability>? capabilities;
  List<String?>? capability;
  DateTime? createdAt;
  DateTime? updatedAt;
  bool? isConsultant;

  /// Per-doctor override for the appointment commission split. Null means
  /// "not set" — falls through to the branch, then clinic, default.
  num? appointmentCommissionPercentage;

  /// Commission when assisting another doctor's appointment (cycle 5).
  num? assistantCommissionPercentage;

  /// The linked user's id (read only), to tell whether the viewer is this doctor.
  String? userId;

  String? id;
  String? error;

  factory Doctor.fromJson(Map<String, dynamic> json) {
    return Doctor(
      name: json["name"],
      image: json["image"],
      password: json["password"],
      phone: json["phone"],
      birthDate: DateTime.tryParse(json["birthDate"] ?? ""),
      qualifications: json["qualifications"],
      branches: json["branches"] == null
          ? []
          : List<BranchElement>.from(
              json["branches"]!.map((x) => BranchElement.fromJson(x))),
      isActive: json["isActive"],
      capabilities: json["capabilities"] == null
          ? []
          : List<Capability>.from(
              json["capabilities"]!.map((x) => Capability.fromJson(x))),
      createdAt: DateTime.tryParse(json["createdAt"] ?? ""),
      updatedAt: DateTime.tryParse(json["updatedAt"] ?? ""),
      clinic: json["clinic"] == null ? null : Clinic.fromJson(json["clinic"]),
      id: json["id"],
      error: json["error"],
      isConsultant: json["isConsultant"],
      appointmentCommissionPercentage:
          json["appointmentCommissionPercentage"],
      assistantCommissionPercentage: json["assistantCommissionPercentage"],
      userId: json["user"] is Map
          ? (json["user"]["id"] ?? json["user"]["_id"])?.toString()
          : json["user"]?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        "name": name,
        "image": image,
        "phone": phone,
        "birthDate": birthDate?.toIso8601String(),
        "qualifications": qualifications,
        "isActive": isActive,
        "capabilities": capabilities?.map((x) => x).toList(),
        "createdAt": createdAt?.toIso8601String(),
        "updatedAt": updatedAt?.toIso8601String(),
        "id": id,
        "password": password,
        "clinic": clinic?.id,
        "error": error,
        "isConsultant": isConsultant,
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

  final Branch? branch;
  final String? availableFrom;
  final String? availableTo;
  final List<String> availableDays;
  final String? id;
  final String? branchId;

  factory BranchElement.fromJson(Map<String, dynamic> json) {
    return BranchElement(
      branch: json["branch"] == null ? null : Branch.fromJson(json["branch"]),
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
