class ClinicsModel {
  ClinicsModel({
    required this.clinics,
    this.total,
    this.totalPages,
    this.error,
  });

  List<Clinic> clinics;
  num? total;
  num? totalPages;
  String? error;

  factory ClinicsModel.fromJson(Map<String, dynamic> json) {
    return ClinicsModel(
      clinics: json["clinics"] == null
          ? []
          : List<Clinic>.from(json["clinics"]!.map((x) => Clinic.fromJson(x))),
      total: json["total"],
      totalPages: json["totalPages"],
      error: json["error"],
    );
  }

  Map<String, dynamic> toJson() => {
        "clinics": clinics.map((x) => x.toJson()).toList(),
        "total": total,
        "totalPages": totalPages,
        "error": error,
      };
}

class Clinic {
  Clinic({
    this.name,
    this.description,
    this.isActive,
    this.defaultDoctorCommissionPercentage,
    this.defaultAssistantCommissionPercentage,
    this.timezone,
    this.createdAt,
    this.updatedAt,
    this.id,
    this.error,
  });

  String? name;
  String? description;
  bool? isActive;

  /// Clinic-wide fallback for the doctor appointment commission split — the
  /// final level after doctor and branch overrides. Null means "not set".
  num? defaultDoctorCommissionPercentage;

  /// Clinic default for the assistant doctor's commission (cycle 5).
  num? defaultAssistantCommissionPercentage;

  /// IANA time zone; doctor shifts are checked in it (cycle 5). Default Africa/Cairo.
  String? timezone;
  DateTime? createdAt;
  DateTime? updatedAt;
  String? id;
  String? error;

  static Clinic fromJson(dynamic json) {
    if (json is String) {
      return Clinic(id: json);
    }
    return Clinic(
      name: json["name"],
      description: json["description"],
      isActive: json["isActive"],
      defaultDoctorCommissionPercentage:
          json["defaultDoctorCommissionPercentage"],
      defaultAssistantCommissionPercentage:
          json["defaultAssistantCommissionPercentage"],
      timezone: json["timezone"],
      createdAt: DateTime.tryParse(json["createdAt"] ?? ""),
      updatedAt: DateTime.tryParse(json["updatedAt"] ?? ""),
      id: json["id"],
      error: json["error"],
    );
  }

  Map<String, dynamic> toJson() => {
        "name": name,
        "description": description,
        "defaultDoctorCommissionPercentage":
            defaultDoctorCommissionPercentage,
        "defaultAssistantCommissionPercentage":
            defaultAssistantCommissionPercentage,
        if (timezone != null && timezone!.isNotEmpty) "timezone": timezone,
        "id": id,
        "error": error,
      };
}
