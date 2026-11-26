import 'package:ocurithm/modules/Clinics/data/model/clinics_model.dart';

class ExaminationTypesModel {
  ExaminationTypesModel({
    this.examinationTypes,
    this.total,
    this.totalPages,
    this.error,
  });

  List<ExaminationType>? examinationTypes;
  num? total;
  num? totalPages;
  String? error;

  factory ExaminationTypesModel.fromJson(Map<String, dynamic> json) {
    return ExaminationTypesModel(
      examinationTypes:
          json["examinationTypes"] == null ? [] : List<ExaminationType>.from(json["examinationTypes"]!.map((x) => ExaminationType.fromJson(x))),
      total: json["total"],
      totalPages: json["totalPages"],
      error: json["error"],
    );
  }

  Map<String, dynamic> toJson() => {
        "examinationTypes": examinationTypes?.map((x) => x?.toJson()).toList(),
        "total": total,
        "totalPages": totalPages,
      };
}

class ExaminationType {
  ExaminationType({
    this.name,
    this.price,
    this.isActive,
    this.createdAt,
    this.updatedAt,
    this.id,
    this.duration,
    this.clinic,
    this.error,
    this.branchPrices,
  });

  /// Branches with their own price; the rest charge [price] (the base price).
  List<ExaminationTypeBranchPrice>? branchPrices;

  String? name;
  Clinic? clinic;
  num? price;
  bool? isActive;
  DateTime? createdAt;
  DateTime? updatedAt;
  String? id;
  num? duration;
  String? error;

  factory ExaminationType.fromJson(Map<String, dynamic> json) {
    return ExaminationType(
      name: json["name"],
      price: json["price"],
      isActive: json["isActive"],
      createdAt: DateTime.tryParse(json["createdAt"] ?? ""),
      updatedAt: DateTime.tryParse(json["updatedAt"] ?? ""),
      id: json["id"],
      duration: json["duration"],
      clinic: json["clinic"] == null ? null : Clinic.fromJson(json["clinic"]),
      error: json["error"],
      branchPrices: json["branchPrices"] is List
          ? (json["branchPrices"] as List)
              .map((x) => ExaminationTypeBranchPrice.fromJson(
                  Map<String, dynamic>.from(x)))
              .toList()
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        "name": name,
        "clinic": clinic?.id,
        "price": price,
        "duration": duration,
        if (branchPrices != null)
          "branchPrices": branchPrices!.map((x) => x.toJson()).toList(),
      };
}

class ExaminationTypeBranchPrice {
  ExaminationTypeBranchPrice({required this.branch, this.branchName, required this.price});

  final String branch;
  final String? branchName;
  final num price;

  factory ExaminationTypeBranchPrice.fromJson(Map<String, dynamic> json) =>
      ExaminationTypeBranchPrice(
        branch: json["branch"].toString(),
        branchName: json["branchName"]?.toString(),
        price: json["price"] is num ? json["price"] : num.tryParse('${json["price"]}') ?? 0,
      );

  Map<String, dynamic> toJson() => {"branch": branch, "price": price};
}
