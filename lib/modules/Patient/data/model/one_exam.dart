import 'package:ocurithm/modules/Clinics/data/model/clinics_model.dart';
import 'package:ocurithm/modules/Patient/data/model/patients_model.dart';

import '../../../Doctor/data/model/doctor_model.dart';
import '../../presentation/views/examination_view/worked_by_card.dart';

class ExaminationModel {
  ExaminationModel(
      {this.error,
      this.message,
      this.examination,
      this.finalization,
      this.doctor,
      this.workedBy});

  final String? error;
  final String? message;
  final Examination? examination;
  final Doctor? doctor;
  final Finalization? finalization;

  /// Who did the work (cycle 5 item 4).
  final WorkedBy? workedBy;

  factory ExaminationModel.fromJson(Map<String, dynamic> json) {
    return ExaminationModel(
      error: json["error"],
      message: json["message"],
      examination: json["examination"] == null
          ? null
          : Examination.fromJson(json["examination"]),
      finalization: json["finalization"] == null
          ? null
          : Finalization.fromJson(json["finalization"]),
      doctor: json["doctor"] == null ? null : Doctor.fromJson(json["doctor"]),
      workedBy: WorkedBy.fromJson(json["workedBy"]),
    );
  }

  Map<String, dynamic> toJson() => {
        "error": error,
        "message": message,
        "examination": examination?.toJson(),
        "doctor": doctor?.toJson(),
        "finalization": finalization?.toJson(),
      };
}

class Examination {
  Examination({
    this.clinic,
    this.patient,
    this.appointment,
    required this.measurements,
    this.createdAt,
    this.updatedAt,
    this.history,
    this.complain,
    this.id,
  });

  final Clinic? clinic;
  final Patient? patient;
  final Appointment? appointment;
  final List<Measurement> measurements;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final History? history;
  final Complain? complain;
  final String? id;

  factory Examination.fromJson(Map<String, dynamic> json) {
    return Examination(
      clinic: json["clinic"] == null ? null : Clinic.fromJson(json["clinic"]),
      patient:
          json["patient"] == null ? null : Patient.fromJson(json["patient"]),
      appointment: json["appointment"] == null
          ? null
          : Appointment.fromJson(json["appointment"]),
      measurements: json["measurements"] == null
          ? []
          : List<Measurement>.from(
              json["measurements"]!.map((x) => Measurement.fromJson(x))),
      createdAt: DateTime.tryParse(json["createdAt"] ?? "")?.toLocal(),
      updatedAt: DateTime.tryParse(json["updatedAt"] ?? "")?.toLocal(),
      history:
          json["history"] == null ? null : History.fromJson(json["history"]),
      complain:
          json["complain"] == null ? null : Complain.fromJson(json["complain"]),
      id: json["id"],
    );
  }

  Map<String, dynamic> toJson() => {
        "clinic": clinic,
        "patient": patient?.toJson(),
        "appointment": appointment?.toJson(),
        "measurements": measurements.map((x) => x.toJson()).toList(),
        "createdAt": createdAt?.toIso8601String(),
        "updatedAt": updatedAt?.toIso8601String(),
        "history": history?.toJson(),
        "complain": complain?.toJson(),
        "id": id,
      };
}

class Appointment {
  Appointment({
    this.datetime,
    this.status,
    this.note,
    this.price,
    this.createBy,
    this.createdAt,
    this.updatedAt,
    this.id,
  });

  final DateTime? datetime;
  final String? status;
  final String? note;
  final num? price;
  final dynamic createBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? id;

  factory Appointment.fromJson(Map<String, dynamic> json) {
    return Appointment(
      datetime: DateTime.tryParse(json["datetime"] ?? ""),
      status: json["status"],
      note: json["note"],
      price: json["price"],
      createBy: json["createBy"],
      createdAt: DateTime.tryParse(json["createdAt"] ?? ""),
      updatedAt: DateTime.tryParse(json["updatedAt"] ?? ""),
      id: json["id"],
    );
  }

  Map<String, dynamic> toJson() => {
        "datetime": datetime?.toIso8601String(),
        "status": status,
        "note": note,
        "price": price,
        "createBy": createBy,
        "createdAt": createdAt?.toIso8601String(),
        "updatedAt": updatedAt?.toIso8601String(),
        "id": id,
      };
}

class Complain {
  Complain({
    this.examination,
    this.complainOne,
    this.complainTwo,
    this.complainThree,
    this.selectedComplaints = const [],
    this.values = const {},
    this.catalogVersion,
    this.createdAt,
    this.updatedAt,
    this.id,
  });

  final String? examination;
  final String? complainOne;
  final String? complainTwo;
  final String? complainThree;
  final List<String> selectedComplaints;
  final Map<String, dynamic> values;
  final num? catalogVersion;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? id;

  factory Complain.fromJson(Map<String, dynamic> json) {
    return Complain(
      examination: json["examination"],
      complainOne: json["complainOne"],
      complainTwo: json["complainTwo"],
      complainThree: json["complainThree"],
      selectedComplaints: json["selectedComplaints"] == null
          ? []
          : List<String>.from(json["selectedComplaints"]!.map((x) => x)),
      values: json["values"] == null
          ? {}
          : Map<String, dynamic>.from(json["values"]),
      catalogVersion: json["catalogVersion"],
      createdAt: DateTime.tryParse(json["createdAt"] ?? ""),
      updatedAt: DateTime.tryParse(json["updatedAt"] ?? ""),
      id: json["id"],
    );
  }

  Map<String, dynamic> toJson() => {
        "examination": examination,
        "complainOne": complainOne,
        "complainTwo": complainTwo,
        "complainThree": complainThree,
        "selectedComplaints": selectedComplaints,
        "values": values,
        "catalogVersion": catalogVersion,
        "createdAt": createdAt?.toIso8601String(),
        "updatedAt": updatedAt?.toIso8601String(),
        "id": id,
      };
}

class History {
  History({
    this.examination,
    this.presentIllness,
    this.pastHistory,
    this.medicationHistory,
    this.familyHistory,
    this.selectedCategories = const [],
    this.values = const {},
    this.catalogVersion,
    this.createdAt,
    this.updatedAt,
    this.id,
  });

  final String? examination;
  final String? presentIllness;
  final String? pastHistory;
  final String? medicationHistory;
  final String? familyHistory;
  final List<String> selectedCategories;
  final Map<String, dynamic> values;
  final num? catalogVersion;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? id;

  factory History.fromJson(Map<String, dynamic> json) {
    return History(
      examination: json["examination"],
      presentIllness: json["presentIllness"],
      pastHistory: json["pastHistory"],
      medicationHistory: json["medicationHistory"],
      familyHistory: json["familyHistory"],
      selectedCategories: json["selectedCategories"] == null
          ? []
          : List<String>.from(json["selectedCategories"]!.map((x) => x)),
      values: json["values"] == null
          ? {}
          : Map<String, dynamic>.from(json["values"]),
      catalogVersion: json["catalogVersion"],
      createdAt: DateTime.tryParse(json["createdAt"] ?? ""),
      updatedAt: DateTime.tryParse(json["updatedAt"] ?? ""),
      id: json["id"],
    );
  }

  Map<String, dynamic> toJson() => {
        "examination": examination,
        "presentIllness": presentIllness,
        "pastHistory": pastHistory,
        "medicationHistory": medicationHistory,
        "familyHistory": familyHistory,
        "selectedCategories": selectedCategories,
        "values": values,
        "catalogVersion": catalogVersion,
        "createdAt": createdAt?.toIso8601String(),
        "updatedAt": updatedAt?.toIso8601String(),
        "id": id,
      };
}

class Measurement {
  Measurement({
    this.eye,
    this.examination,
    this.autorefSpherical,
    this.autorefCylindrical,
    this.autorefAxis,
    this.ucva,
    this.bcva,
    this.refinedRefractionSpherical,
    this.cycloplegicSpherical,
    this.cycloplegicCylindrical,
    this.cycloplegicAxis,
    this.refinedRefractionCylindrical,
    this.refinedRefractionAxis,
    this.iop,
    this.meansOfMeasurement,
    this.acquireAnotherIopMeasurement,
    this.pupilsShape,
    this.pupilsLightReflexTest,
    this.pupilsNearReflexTest,
    this.pupilsSwingingFlashLightTest,
    this.pupilsOtherDisorders,
    this.eyelidPtosis,
    this.eyelidLagophthalmos,
    this.palpableLymphNodes,
    this.palpableTemporalArtery,
    this.exophthalmometry,
    this.cornea,
    this.anteriorChamber,
    this.iris,
    this.lens,
    this.anteriorVitreous,
    this.fundusOpticDisc,
    this.fundusMacula,
    this.fundusVessels,
    this.fundusPeriphery,
    this.cupDiscRatio,
    this.vitreousHemorrhageGrade,
    this.lids,
    this.lashes,
    this.sclera,
    this.conjunctiva,
    this.lacrimalSystem,
    this.topLeft,
    this.topRight,
    this.bottomLeft,
    this.bottomRight,
    this.createdAt,
    this.updatedAt,
    this.id,
    this.nearVisionAddition,
    this.oldSpherical,
    this.oldCylindrical,
    this.oldAxis,
    this.oldGlassesVa,
  });

  final String? eye;
  final String? examination;
  final dynamic oldSpherical;
  final dynamic oldCylindrical;
  final dynamic oldAxis;
  final dynamic oldGlassesVa;
  final dynamic autorefSpherical;
  final dynamic autorefCylindrical;
  final dynamic autorefAxis;
  final dynamic ucva;
  final dynamic bcva;
  final dynamic refinedRefractionSpherical;

  // Cycloplegic refraction — present only on visits resumed under a save reason
  // that allowed it.
  final dynamic cycloplegicSpherical;
  final dynamic cycloplegicCylindrical;
  final dynamic cycloplegicAxis;
  final dynamic refinedRefractionCylindrical;
  final dynamic refinedRefractionAxis;
  final dynamic iop;
  final dynamic meansOfMeasurement;
  final dynamic acquireAnotherIopMeasurement;
  final dynamic pupilsShape;
  final dynamic pupilsLightReflexTest;
  final dynamic pupilsNearReflexTest;
  final dynamic pupilsSwingingFlashLightTest;
  final dynamic pupilsOtherDisorders;
  final dynamic eyelidPtosis;
  final dynamic eyelidLagophthalmos;
  final dynamic palpableLymphNodes;
  final dynamic palpableTemporalArtery;
  final dynamic exophthalmometry;
  final dynamic cornea;
  final dynamic anteriorChamber;
  final dynamic iris;
  final dynamic lens;
  final dynamic anteriorVitreous;
  final dynamic fundusOpticDisc;
  final dynamic fundusMacula;
  final dynamic fundusVessels;
  final dynamic fundusPeriphery;
  final num? cupDiscRatio;
  final String? vitreousHemorrhageGrade;
  final dynamic nearVisionAddition;
  final String? lids;
  final String? lashes;
  final String? sclera;
  final String? conjunctiva;
  final String? lacrimalSystem;
  final num? topLeft;
  final num? topRight;
  final num? bottomLeft;
  final num? bottomRight;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? id;

  factory Measurement.fromJson(Map<String, dynamic> json) {
    return Measurement(
      eye: json["eye"],
      examination: json["examination"],
      oldSpherical: json["oldSpherical"],
      oldCylindrical: json["oldCylindrical"],
      oldAxis: json["oldAxis"],
      oldGlassesVa: json["oldGlassesVa"],
      autorefSpherical: json["autorefSpherical"],
      autorefCylindrical: json["autorefCylindrical"],
      nearVisionAddition: json["nearVisionAddition"],
      autorefAxis: json["autorefAxis"],
      ucva: json["ucva"],
      bcva: json["bcva"],
      refinedRefractionSpherical: json["refinedRefractionSpherical"],
      cycloplegicSpherical: json["cycloplegicSpherical"],
      cycloplegicCylindrical: json["cycloplegicCylindrical"],
      cycloplegicAxis: json["cycloplegicAxis"],
      refinedRefractionCylindrical: json["refinedRefractionCylindrical"],
      refinedRefractionAxis: json["refinedRefractionAxis"],
      iop: json["iop"],
      meansOfMeasurement: json["meansOfMeasurement"],
      acquireAnotherIopMeasurement: json["acquireAnotherIOPMeasurement"],
      pupilsShape: json["pupilsShape"],
      pupilsLightReflexTest: json["pupilsLightReflexTest"],
      pupilsNearReflexTest: json["pupilsNearReflexTest"],
      pupilsSwingingFlashLightTest: json["pupilsSwingingFlashLightTest"],
      pupilsOtherDisorders: json["pupilsOtherDisorders"],
      eyelidPtosis: json["eyelidPtosis"],
      eyelidLagophthalmos: json["eyelidLagophthalmos"],
      palpableLymphNodes: json["palpableLymphNodes"],
      palpableTemporalArtery: json["palpableTemporalArtery"],
      exophthalmometry: json["exophthalmometry"],
      cornea: json["cornea"],
      anteriorChamber: json["anteriorChamber"],
      iris: json["iris"],
      lens: json["lens"],
      anteriorVitreous: json["anteriorVitreous"],
      fundusOpticDisc: json["fundusOpticDisc"],
      fundusMacula: json["fundusMacula"],
      fundusVessels: json["fundusVessels"],
      fundusPeriphery: json["fundusPeriphery"],
      cupDiscRatio: json["cupDiscRatio"],
      vitreousHemorrhageGrade: json["vitreousHemorrhageGrade"],
      lids: json["lids"],
      lashes: json["lashes"],
      sclera: json["sclera"],
      conjunctiva: json["conjunctiva"],
      lacrimalSystem: json["lacrimalSystem"],
      topLeft: json["topLeft"],
      topRight: json["topRight"],
      bottomLeft: json["bottomLeft"],
      bottomRight: json["bottomRight"],
      createdAt: DateTime.tryParse(json["createdAt"] ?? ""),
      updatedAt: DateTime.tryParse(json["updatedAt"] ?? ""),
      id: json["id"],
    );
  }

  Map<String, dynamic> toJson() => {
        "eye": eye,
        "examination": examination,
        "autorefSpherical": autorefSpherical,
        "autorefCylindrical": autorefCylindrical,
        "autorefAxis": autorefAxis,
        "ucva": ucva,
        "bcva": bcva,
        "refinedRefractionSpherical": refinedRefractionSpherical,
        "cycloplegicSpherical": cycloplegicSpherical,
        "cycloplegicCylindrical": cycloplegicCylindrical,
        "cycloplegicAxis": cycloplegicAxis,
        "refinedRefractionCylindrical": refinedRefractionCylindrical,
        "refinedRefractionAxis": refinedRefractionAxis,
        "iop": iop,
        "meansOfMeasurement": meansOfMeasurement,
        "acquireAnotherIOPMeasurement": acquireAnotherIopMeasurement,
        "pupilsShape": pupilsShape,
        "pupilsLightReflexTest": pupilsLightReflexTest,
        "pupilsNearReflexTest": pupilsNearReflexTest,
        "pupilsSwingingFlashLightTest": pupilsSwingingFlashLightTest,
        "pupilsOtherDisorders": pupilsOtherDisorders,
        "eyelidPtosis": eyelidPtosis,
        "eyelidLagophthalmos": eyelidLagophthalmos,
        "palpableLymphNodes": palpableLymphNodes,
        "palpableTemporalArtery": palpableTemporalArtery,
        "exophthalmometry": exophthalmometry,
        "cornea": cornea,
        "anteriorChamber": anteriorChamber,
        "iris": iris,
        "lens": lens,
        "anteriorVitreous": anteriorVitreous,
        "fundusOpticDisc": fundusOpticDisc,
        "fundusMacula": fundusMacula,
        "fundusVessels": fundusVessels,
        "fundusPeriphery": fundusPeriphery,
        "cupDiscRatio": cupDiscRatio,
        "vitreousHemorrhageGrade": vitreousHemorrhageGrade,
        "lids": lids,
        "lashes": lashes,
        "sclera": sclera,
        "conjunctiva": conjunctiva,
        "lacrimalSystem": lacrimalSystem,
        "topLeft": topLeft,
        "topRight": topRight,
        "bottomLeft": bottomLeft,
        "bottomRight": bottomRight,
        "createdAt": createdAt?.toIso8601String(),
        "updatedAt": updatedAt?.toIso8601String(),
        "id": id,
      };
}

class Finalization {
  Finalization({
    this.examination,
    this.diagnosis,
    required this.medicine,
    required this.actions,
    this.createdAt,
    this.updatedAt,
    this.id,
  });

  final String? examination;
  final String? diagnosis;
  final List<Action> actions;
  final List<Medicine> medicine;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? id;

  factory Finalization.fromJson(Map<String, dynamic> json) {
    return Finalization(
      examination: json["examination"],
      diagnosis: json["diagnosis"],
      actions: json["actions"] == null
          ? []
          : List<Action>.from(json["actions"]!.map((x) => Action.fromJson(x))),
      medicine: json["medicine"] == null
          ? []
          : List<Medicine>.from(
              json["medicine"]!.map((x) => Medicine.fromJson(x))),
      createdAt: json["createdAt"] == null
          ? null
          : DateTime.tryParse(json["createdAt"] ?? "")?.toLocal(),
      updatedAt: DateTime.tryParse(json["updatedAt"] ?? ""),
      id: json["id"],
    );
  }

  Map<String, dynamic> toJson() => {
        "examination": examination,
        "diagnosis": diagnosis,
        "actions": actions.map((x) => x.toJson()).toList(),
        "createdAt": createdAt?.toIso8601String(),
        "updatedAt": updatedAt?.toIso8601String(),
        "id": id,
      };
}

class Action {
  Action({
    this.action,
    this.eye,
    this.data,
    required this.metaData,
    this.id,
    this.actionId,
    this.medicine = const [],
    this.nStyle,
    this.refractionSource,
  });

  String? action;
  String? eye;
  String? data;
  List<String> metaData;
  List<Medicine> medicine;
  String? id;
  String? actionId;

  /// Glasses prescriptions only. 'auto' folds the near-vision addition into the
  /// printed N-row spherical value; 'manual' prints "add <value>" instead.
  /// Unset reads as 'manual', which is how the printout behaved before the setting
  /// existed.
  String? nStyle;

  /// Glasses prescriptions only: `autorefraction`, `refined` or `cycloplegic`.
  /// Unset reads as refined.
  String? refractionSource;

  factory Action.fromJson(Map<String, dynamic> json) {
    return Action(
      action: json["action"],
      eye: json["eye"],
      data: json["data"],
      metaData: json["metaData"] == null
          ? []
          : List<String>.from(json["metaData"]!.map((x) => x)),
      medicine: json["medicine"] == null
          ? []
          : List<Medicine>.from(
              json["medicine"]!.map((x) => Medicine.fromJson(x))),
      id: json["_id"],
      actionId: json["id"],
      nStyle: json["nStyle"],
      refractionSource: json["refractionSource"],
    );
  }

  Map<String, dynamic> toJson() => {
        "action": action,
        "eye": eye,
        "data": data,
        "medicine": medicine.map((x) => x.toJson()).toList(),
        "metaData": metaData.map((x) => x).toList(),
        "_id": id,
        "id": actionId,
        if (nStyle != null) "nStyle": nStyle,
        if (refractionSource != null) "refractionSource": refractionSource,
      };
}

class Medicine {
  Medicine({
    this.name,
    this.dosage,
    this.duration,
    this.id,
    this.medicineId,
  });

  final String? name;
  final String? dosage;
  final String? duration;
  final String? id;
  final String? medicineId;

  factory Medicine.fromJson(Map<String, dynamic> json) {
    return Medicine(
      name: json["name"],
      dosage: json["dosage"],
      duration: json["duration"],
      id: json["_id"],
      medicineId: json["id"],
    );
  }

  Map<String, dynamic> toJson() => {
        "name": name,
        "dosage": dosage,
        "duration": duration,
        "_id": medicineId,
      };
}
